#!/bin/bash

cat << 'INNER_EOF' > server.js
const express = require('express');
const bodyParser = require('body-parser');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const app = express();
const PORT = 3000;
const ADMIN_PIN = '1234';
const DATA_FILE = path.join(__dirname, 'data.json');

app.set('view engine', 'ejs');
app.use(bodyParser.urlencoded({ extended: true }));
app.use(express.json());
app.use(express.static('public'));

const storage = multer.diskStorage({
    destination: function (req, file, cb) {
        cb(null, 'public/uploads/');
    },
    filename: function (req, file, cb) {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
        cb(null, uniqueSuffix + path.extname(file.originalname));
    }
});
const upload = multer({ storage: storage });

function loadNews() {
    try {
        if (fs.existsSync(DATA_FILE)) {
            const raw = fs.readFileSync(DATA_FILE, 'utf8');
            const parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) return parsed;
        }
    } catch (err) {
        console.error('خطأ في قراءة البيانات:', err);
    }
    return [];
}

function saveNews(items) {
    try {
        fs.writeFileSync(DATA_FILE, JSON.stringify(items, null, 2), 'utf8');
    } catch (err) {
        console.error('خطأ في حفظ البيانات:', err);
    }
}

let news = loadNews();

let meetingState = {
    topic: 'اجتماع أهالي ومغتربي العزازة النفيعاب',
    attendees: [],
    mics: [
        { slot: 1, holder: null, role: 'مدير الاجتماع', locked: false, muted: false },
        { slot: 2, holder: null, role: 'متحدث', locked: false, muted: false },
        { slot: 3, holder: null, role: 'متحدث', locked: false, muted: false },
        { slot: 4, holder: null, role: 'متحدث', locked: false, muted: false },
        { slot: 5, holder: null, role: 'متحدث', locked: false, muted: false }
    ]
};

app.get('/', (req, res) => {
    res.redirect('/home');
});

app.get('/home', (req, res) => {
    const sortedNews = [...news].sort((a, b) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0));
    res.render('index', { news: sortedNews, meeting: meetingState });
});

app.post('/add-post', upload.single('image'), (req, res) => {
    const author = (req.body.author || '').trim();
    const category = (req.body.category || 'جديد القرية').trim();
    const title = (req.body.title || '').trim();
    const content = (req.body.content || '').trim();
    const nafeerNeed = (req.body.nafeerNeed || '').trim();
    const nafeerStatus = (req.body.nafeerStatus || '').trim();

    if (author && title && content) {
        news.unshift({
            id: Date.now(),
            author,
            category,
            title,
            content,
            nafeerNeed,
            nafeerStatus,
            pinned: false,
            likes: 0,
            participants: 0,
            image: req.file ? '/uploads/' + req.file.filename : '',
            date: new Date().toISOString().slice(0, 10),
            comments: []
        });
        saveNews(news);
    }
    res.redirect('/home');
});

app.post('/react/:id/:type', (req, res) => {
    const postId = parseInt(req.params.id);
    const post = news.find(p => p.id === postId);
    if (post) {
        if (req.params.type === 'like') post.likes = (post.likes || 0) + 1;
        if (req.params.type === 'join') post.participants = (post.participants || 0) + 1;
        saveNews(news);
    }
    res.redirect('/home');
});

app.post('/add-comment/:id', (req, res) => {
    const postId = parseInt(req.params.id);
    const post = news.find(p => p.id === postId);
    const isOfficial = req.body.isOfficial === 'yes';

    if (post && req.body.author && req.body.text) {
        post.comments.push({
            id: Date.now(),
            author: req.body.author.trim(),
            text: req.body.text.trim(),
            isOfficial: isOfficial,
            time: new Date().toLocaleTimeString('ar-SD', { hour: '2-digit', minute: '2-digit' })
        });
        saveNews(news);
    }
    res.redirect('/home');
});

app.post('/admin/post/:id', (req, res) => {
    const postId = parseInt(req.params.id);
    const { pin, action } = req.body;
    if (pin === ADMIN_PIN) {
        if (action === 'delete') {
            news = news.filter(p => p.id !== postId);
        } else if (action === 'pin') {
            const post = news.find(p => p.id === postId);
            if (post) post.pinned = !post.pinned;
        }
        saveNews(news);
    }
    res.redirect('/home');
});

app.post('/admin/comment/:postId/:commentId', (req, res) => {
    const postId = parseInt(req.params.postId);
    const commentId = parseInt(req.params.commentId);
    if (req.body.pin === ADMIN_PIN) {
        const post = news.find(p => p.id === postId);
        if (post) {
            post.comments = post.comments.filter(c => c.id !== commentId);
            saveNews(news);
        }
    }
    res.redirect('/home');
});

app.get('/api/meeting', (req, res) => {
    res.json(meetingState);
});

app.post('/api/meeting/action', (req, res) => {
    const { action, userName, slot, targetUser, topic } = req.body;
    const cleanUser = (userName || '').trim();

    if (action === 'join' && cleanUser) {
        if (!meetingState.attendees.includes(cleanUser)) {
            meetingState.attendees.push(cleanUser);
        }
        if (!meetingState.mics[0].holder && !meetingState.mics[0].locked) {
            meetingState.mics[0].holder = cleanUser;
            meetingState.mics[0].muted = false;
        }
    } else if (action === 'leave' && cleanUser) {
        meetingState.attendees = meetingState.attendees.filter(u => u !== cleanUser);
        meetingState.mics.forEach(m => {
            if (m.holder === cleanUser) {
                m.holder = null;
                m.muted = false;
            }
        });
    } else if (action === 'take_mic' && cleanUser) {
        const mic = meetingState.mics.find(m => m.slot === Number(slot));
        if (mic && !mic.locked && !mic.holder) {
            meetingState.mics.forEach(m => { if (m.holder === cleanUser) m.holder = null; });
            mic.holder = cleanUser;
            mic.muted = false;
        }
    } else if (action === 'drop_mic' && cleanUser) {
        const mic = meetingState.mics.find(m => m.slot === Number(slot));
        if (mic && (mic.holder === cleanUser || meetingState.mics[0].holder === cleanUser)) {
            mic.holder = null;
            mic.muted = false;
        }
    } else if (action === 'toggle_mute') {
        const mic = meetingState.mics.find(m => m.slot === Number(slot));
        if (mic && (mic.holder === cleanUser || meetingState.mics[0].holder === cleanUser)) {
            mic.muted = !mic.muted;
        }
    } else if (action === 'toggle_lock') {
        if (meetingState.mics[0].holder === cleanUser) {
            const mic = meetingState.mics.find(m => m.slot === Number(slot));
            if (mic && mic.slot !== 1) {
                mic.locked = !mic.locked;
                if (mic.locked) mic.holder = null;
            }
        }
    } else if (action === 'invite_mic') {
        if (meetingState.mics[0].holder === cleanUser && targetUser) {
            const mic = meetingState.mics.find(m => m.slot === Number(slot));
            if (mic && !mic.locked) {
                meetingState.mics.forEach(m => { if (m.holder === targetUser) m.holder = null; });
                mic.holder = targetUser;
                mic.muted = false;
            }
        }
    } else if (action === 'update_topic' && topic) {
        if (meetingState.mics[0].holder === cleanUser) {
            meetingState.topic = topic.trim();
        }
    }

    res.json(meetingState);
});

app.listen(PORT, '0.0.0.0', () => {
    console.log('✅ تطبيق نبض العزازة النفيعاب المطور يعمل على: http://127.0.0.1:3000/home');
});
INNER_EOF

cat << 'INNER_EOF' > views/index.ejs
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <title>نبض العزازة النفيعاب</title>
    <style>
        :root {
            --bg-main: #081412;
            --card-bg: #102420;
            --card-alt: #16322d;
            --gold: #e5a922;
            --emerald: #18a572;
            --danger: #d63636;
            --blue-live: #2589bd;
            --text-light: #f2f7f5;
            --text-dim: #a8c0ba;
            --border: #244c44;
        }

        * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }

        body {
            font-family: Tahoma, Arial, sans-serif;
            background-color: var(--bg-main);
            color: var(--text-light);
            margin: 0;
            padding: 0;
            padding-bottom: 78px;
        }

        .app-topbar {
            position: sticky;
            top: 0;
            z-index: 100;
            background: linear-gradient(90deg, #0b3d34, #13574a);
            border-bottom: 2px solid var(--gold);
            padding: 12px 15px;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }
        .app-topbar h1 {
            margin: 0;
            font-size: 1.15em;
            color: #fff;
        }
        .live-status-pill {
            background: rgba(0, 0, 0, 0.35);
            border: 1px solid var(--emerald);
            color: #6ef2be;
            padding: 4px 10px;
            border-radius: 3px;
            font-size: 0.76em;
            font-weight: bold;
        }

        .alert-ticker-wrap {
            background-color: #3b0d0d;
            border-bottom: 1px solid var(--danger);
            color: #ffdede;
            overflow: hidden;
            white-space: nowrap;
            padding: 7px 0;
            font-size: 0.84em;
            font-weight: bold;
        }
        .alert-ticker-text {
            display: inline-block;
            padding-left: 100%;
            animation: tickerMove 18s linear infinite;
        }
        @keyframes tickerMove {
            0% { transform: translateX(-100%); }
            100% { transform: translateX(100%); }
        }

        .screen-container { padding: 13px; }
        .app-screen { display: none; }
        .app-screen.active { display: block; animation: fadeIn 0.2s ease-in; }
        @keyframes fadeIn { from { opacity: 0.4; } to { opacity: 1; } }

        .search-bar-box {
            margin-bottom: 12px;
        }
        .search-bar-box input {
            margin-bottom: 0;
            border-color: var(--gold);
            background: var(--card-bg);
        }

        .rect-card {
            background: var(--card-bg);
            border: 1px solid var(--border);
            border-right: 4px solid var(--emerald);
            border-radius: 4px;
            padding: 14px;
            margin-bottom: 14px;
        }
        .rect-card.nafeer-border { border-right-color: var(--danger); }
        .rect-card.expat-border { border-right-color: var(--gold); }
        .rect-card.pinned-post {
            border: 1px solid var(--gold);
            border-right: 5px solid var(--gold);
            background: #152b25;
        }

        .pin-banner {
            background: rgba(229, 169, 34, 0.16);
            color: #ffe69c;
            font-size: 0.78em;
            font-weight: bold;
            padding: 4px 8px;
            border-radius: 3px;
            margin-bottom: 8px;
            display: inline-block;
        }

        .post-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            border-bottom: 1px solid var(--border);
            padding-bottom: 8px;
            margin-bottom: 10px;
            font-size: 0.85em;
        }
        .author-name { color: #ffe69c; font-weight: bold; }
        .cat-badge {
            background: var(--card-alt);
            border: 1px solid var(--border);
            color: #6ef2be;
            padding: 2px 8px;
            border-radius: 3px;
            font-size: 0.8em;
        }

        .nafeer-meta-box {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
            margin-bottom: 10px;
        }
        .nafeer-chip {
            background: #2c1414;
            border: 1px solid #692828;
            color: #ffb8b8;
            font-size: 0.78em;
            padding: 3px 8px;
            border-radius: 3px;
            font-weight: bold;
        }

        .post-title { margin: 0 0 8px; font-size: 1.1em; color: #fff; }
        .post-text { margin: 0 0 10px; color: var(--text-dim); line-height: 1.6; font-size: 0.92em; }
        .post-img {
            width: 100%;
            max-height: 320px;
            object-fit: cover;
            border-radius: 3px;
            border: 1px solid var(--border);
            margin-bottom: 10px;
        }
        .post-footer-date { font-size: 0.75em; color: #849e98; margin-bottom: 10px; }

        .reaction-row {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
            margin-bottom: 10px;
        }
        .react-btn {
            background: var(--card-alt);
            border: 1px solid var(--border);
            color: var(--text-light);
            padding: 6px 10px;
            border-radius: 3px;
            font-size: 0.82em;
            cursor: pointer;
            font-family: inherit;
        }
        .react-btn.join-btn {
            border-color: #703030;
            color: #ffb8b8;
        }

        .official-comments-list {
            margin-top: 10px;
            border-top: 1px dashed var(--border);
            padding-top: 10px;
        }
        .comment-box-item {
            background: var(--card-alt);
            border-right: 3px solid var(--emerald);
            padding: 8px 10px;
            border-radius: 3px;
            margin-bottom: 7px;
        }
        .comment-box-item.is-official {
            background: #2b230d;
            border-right: 4px solid var(--gold);
            border: 1px solid #6b5317;
        }
        .official-tag {
            background: var(--gold);
            color: #111;
            font-size: 0.72em;
            font-weight: bold;
            padding: 1px 6px;
            border-radius: 2px;
            margin-right: 6px;
        }

        .action-links-row {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 8px;
            margin-top: 8px;
        }
        .toggle-comment-btn {
            background: transparent;
            border: 1px solid var(--border);
            color: var(--text-dim);
            padding: 6px 10px;
            border-radius: 3px;
            font-size: 0.8em;
            cursor: pointer;
            font-family: inherit;
        }
        .comment-drawer, .admin-drawer {
            display: none;
            margin-top: 10px;
            background: var(--bg-main);
            padding: 10px;
            border: 1px solid var(--border);
            border-radius: 3px;
        }

        .meeting-header-card {
            background: linear-gradient(135deg, #102c28, #193b35);
            border: 1px solid var(--gold);
            border-radius: 4px;
            padding: 14px;
            margin-bottom: 14px;
        }
        .mics-grid {
            display: grid;
            grid-template-columns: repeat(2, 1fr);
            gap: 10px;
            margin-bottom: 14px;
        }
        .mic-slot-card {
            background: var(--card-bg);
            border: 1px solid var(--border);
            border-radius: 4px;
            padding: 11px;
            text-align: center;
            position: relative;
        }
        .mic-slot-card.slot-host {
            grid-column: span 2;
            border: 2px solid var(--gold);
            background: #1c2d26;
        }
        .mic-slot-card.occupied {
            border-color: var(--emerald);
        }
        .mic-slot-card.locked {
            border-color: var(--danger);
            opacity: 0.8;
        }
        .mic-circle {
            width: 48px;
            height: 48px;
            margin: 0 auto 8px;
            border-radius: 50%;
            background: var(--card-alt);
            border: 2px solid var(--border);
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1.35em;
        }
        .mic-slot-card.occupied .mic-circle {
            border-color: var(--emerald);
            box-shadow: 0 0 10px rgba(24, 165, 114, 0.45);
        }
        .mic-controls {
            display: flex;
            gap: 5px;
            justify-content: center;
            flex-wrap: wrap;
            margin-top: 8px;
        }
        .mini-btn {
            background: var(--card-alt);
            border: 1px solid var(--border);
            color: var(--text-light);
            padding: 4px 8px;
            border-radius: 3px;
            font-size: 0.75em;
            cursor: pointer;
            font-family: inherit;
        }
        .mini-btn.gold { background: var(--gold); color: #111; border-color: var(--gold); font-weight: bold; }
        .mini-btn.danger { background: #4a1515; border-color: var(--danger); color: #ffd4d4; }

        .attendees-list {
            display: flex;
            flex-wrap: wrap;
            gap: 8px;
        }
        .attendee-badge {
            background: var(--card-alt);
            border: 1px solid var(--border);
            padding: 6px 10px;
            border-radius: 3px;
            font-size: 0.83em;
            display: flex;
            align-items: center;
            gap: 6px;
        }

        input[type="text"], input[type="password"], select, textarea, input[type="file"] {
            width: 100%;
            padding: 10px;
            margin-bottom: 9px;
            background: var(--bg-main);
            color: var(--text-light);
            border: 1px solid var(--border);
            border-radius: 3px;
            font-family: inherit;
            font-size: 0.9em;
        }
        .btn-primary {
            width: 100%;
            background: var(--emerald);
            color: #041711;
            border: none;
            padding: 11px;
            border-radius: 3px;
            font-weight: bold;
            font-size: 0.95em;
            cursor: pointer;
            font-family: inherit;
        }
        .btn-gold {
            width: 100%;
            background: var(--gold);
            color: #111;
            border: none;
            padding: 10px;
            border-radius: 3px;
            font-weight: bold;
            cursor: pointer;
            font-family: inherit;
        }

        .empty-state {
            text-align: center;
            padding: 35px 15px;
            background: var(--card-bg);
            border: 1px dashed var(--border);
            border-radius: 4px;
            color: var(--text-dim);
        }

        .bottom-nav {
            position: fixed;
            bottom: 0;
            right: 0;
            left: 0;
            height: 64px;
            background: #0d1f1c;
            border-top: 2px solid var(--border);
            display: flex;
            justify-content: space-around;
            align-items: center;
            z-index: 200;
        }
        .nav-tab {
            flex: 1;
            height: 100%;
            background: none;
            border: none;
            color: var(--text-dim);
            display: flex;
            flex-direction: column;
            align-items: center;
            justify-content: center;
            font-family: inherit;
            font-size: 0.72em;
            font-weight: bold;
            cursor: pointer;
            gap: 3px;
            padding: 0 2px;
        }
        .nav-tab.active {
            color: var(--gold);
            background: rgba(229, 169, 34, 0.08);
            border-top: 3px solid var(--gold);
        }
        .nav-icon { font-size: 1.25em; }
    </style>
</head>
<body>

    <div class="app-topbar">
        <h1>نبض العزازة النفيعاب</h1>
        <span class="live-status-pill">● منصة القرية</span>
    </div>

    <div class="alert-ticker-wrap">
        <div class="alert-ticker-text">
            ⚠️ تنبيه هام: هذا التطبيق مخصص حصرياً لأهالي ومغتربي منطقة العزازة النفيعاب فقط — جميع المنشورات تظهر لكافة الأعضاء ⚠️
        </div>
    </div>

    <div class="screen-container">

        <div id="screen-home" class="app-screen active">
            <div class="search-bar-box">
                <input type="text" id="feedSearchInput" onkeyup="filterFeedPosts()" placeholder="🔍 ابحث في منشورات القرية، النفير، أو المغتربين...">
            </div>

            <% if (news.length === 0) { %>
                <div class="empty-state">
                    <h3>لا توجد منشورات بعد</h3>
                    <p>أي منشور يضيفه أي عضو من تبويب <strong>"نشر / هويتي"</strong> سيظهر هنا للجميع فوراً.</p>
                </div>
            <% } %>

            <div id="allPostsContainer">
                <% news.forEach(item => { %>
                    <%
                        let borderClass = '';
                        if (item.category === 'النفير') borderClass = 'nafeer-border';
                        if (item.category === 'أخبار المغتربين') borderClass = 'expat-border';
                        if (item.pinned) borderClass += ' pinned-post';
                    %>
                    <div class="rect-card feed-item <%= borderClass %>" data-search="<%= (item.title + ' ' + item.content + ' ' + item.author + ' ' + item.category).toLowerCase() %>">
                        <% if (item.pinned) { %>
                            <div class="pin-banner">📌 منشور مثبت من إدارة القرية</div>
                        <% } %>

                        <div class="post-header">
                            <span class="author-name">👤 <%= item.author %></span>
                            <span class="cat-badge"><%= item.category %></span>
                        </div>

                        <% if (item.category === 'النفير' && (item.nafeerNeed || item.nafeerStatus)) { %>
                            <div class="nafeer-meta-box">
                                <% if (item.nafeerNeed) { %><span class="nafeer-chip">الاحتياج: <%= item.nafeerNeed %></span><% } %>
                                <% if (item.nafeerStatus) { %><span class="nafeer-chip">الحالة: <%= item.nafeerStatus %></span><% } %>
                            </div>
                        <% } %>

                        <h3 class="post-title"><%= item.title %></h3>
                        <p class="post-text"><%= item.content %></p>

                        <% if (item.image) { %>
                            <img src="<%= item.image %>" alt="<%= item.title %>" class="post-img">
                        <% } %>

                        <div class="post-footer-date">تاريخ النشر: <%= item.date %></div>

                        <div class="reaction-row">
                            <form action="/react/<%= item.id %>/like" method="POST" style="margin:0;">
                                <button type="submit" class="react-btn">👍 أؤيد / مبارك (<%= item.likes || 0 %>)</button>
                            </form>
                            <% if (item.category === 'النفير') { %>
                                <form action="/react/<%= item.id %>/join" method="POST" style="margin:0;">
                                    <button type="submit" class="react-btn join-btn">🤝 سأشارك في النفير (<%= item.participants || 0 %>)</button>
                                </form>
                            <% } %>
                        </div>

                        <% if (item.comments && item.comments.length > 0) { %>
                            <div class="official-comments-list">
                                <% item.comments.forEach(comment => { %>
                                    <div class="comment-box-item <%= comment.isOfficial ? 'is-official' : '' %>">
                                        <div style="display:flex; justify-content:space-between; font-size:0.8em; margin-bottom:4px;">
                                            <span style="color:#ffe69c; font-weight:bold;">
                                                <%= comment.author %>
                                                <% if (comment.isOfficial) { %>
                                                    <span class="official-tag">تعليق رسمي</span>
                                                <% } %>
                                            </span>
                                            <span style="color:#8da6a0;"><%= comment.time %></span>
                                        </div>
                                        <p style="margin:0; font-size:0.88em;"><%= comment.text %></p>
                                    </div>
                                <% }); %>
                            </div>
                        <% } %>

                        <div class="action-links-row">
                            <button type="button" class="toggle-comment-btn" onclick="toggleBox('comment-drawer-<%= item.id %>')">
                                💬 تعليق / رد رسمي
                            </button>
                            <button type="button" class="toggle-comment-btn" onclick="toggleBox('admin-drawer-<%= item.id %>')">
                                ⚙️ إدارة
                            </button>
                        </div>

                        <div id="comment-drawer-<%= item.id %>" class="comment-drawer">
                            <form action="/add-comment/<%= item.id %>" method="POST" onsubmit="return fillCommentAuthor(this)">
                                <input type="text" name="author" class="auto-author-input" placeholder="الاسم والصفة" required>
                                <textarea name="text" rows="2" placeholder="اكتب التعليق..." required></textarea>
                                <label style="display:flex; align-items:center; gap:6px; font-size:0.84em; color:#ffe69c; margin-bottom:8px;">
                                    <input type="checkbox" name="isOfficial" value="yes" style="width:auto; margin:0;">
                                    نشر كـ "تعليق رسمي"
                                </label>
                                <button type="submit" class="btn-gold">إرسال التعليق</button>
                            </form>
                        </div>

                        <div id="admin-drawer-<%= item.id %>" class="admin-drawer">
                            <form action="/admin/post/<%= item.id %>" method="POST" style="display:flex; gap:6px; flex-wrap:wrap;">
                                <input type="password" name="pin" placeholder="رمز الإدارة (1234)" required style="flex:1; min-width:120px; margin:0;">
                                <button type="submit" name="action" value="pin" class="mini-btn gold"><%= item.pinned ? 'إلغاء التثبيت' : 'تثبيت' %></button>
                                <button type="submit" name="action" value="delete" class="mini-btn danger">حذف المنشور</button>
                            </form>
                        </div>
                    </div>
                <% }); %>
            </div>
        </div>

        <div id="screen-nafeer" class="app-screen">
            <h2 style="margin-top:0; font-size:1.1em; color:#ff8a8a; border-bottom:1px solid var(--border); padding-bottom:8px;">🤝 نفير ومبادرات العزازة النفيعاب</h2>
            <% const nafeerList = news.filter(i => i.category === 'النفير'); %>
            <% if (nafeerList.length === 0) { %>
                <div class="empty-state">لا توجد نداءات نفير منشورة حالياً.</div>
            <% } %>
            <% nafeerList.forEach(item => { %>
                <div class="rect-card nafeer-border">
                    <div class="post-header">
                        <span class="author-name">👤 <%= item.author %></span>
                        <span class="cat-badge">النفير</span>
                    </div>
                    <div class="nafeer-meta-box">
                        <% if (item.nafeerNeed) { %><span class="nafeer-chip">الاحتياج: <%= item.nafeerNeed %></span><% } %>
                        <% if (item.nafeerStatus) { %><span class="nafeer-chip">الحالة: <%= item.nafeerStatus %></span><% } %>
                    </div>
                    <h3 class="post-title"><%= item.title %></h3>
                    <p class="post-text"><%= item.content %></p>
                    <% if (item.image) { %><img src="<%= item.image %>" class="post-img"><% } %>
                </div>
            <% }); %>
        </div>

        <div id="screen-expats" class="app-screen">
            <h2 style="margin-top:0; font-size:1.1em; color:var(--gold); border-bottom:1px solid var(--border); padding-bottom:8px;">✈️ ركن مغتربي العزازة النفيعاب</h2>
            <% const expatList = news.filter(i => i.category === 'أخبار المغتربين'); %>
            <% if (expatList.length === 0) { %>
                <div class="empty-state">لا توجد منشورات في قسم المغتربين حالياً.</div>
            <% } %>
            <% expatList.forEach(item => { %>
                <div class="rect-card expat-border">
                    <div class="post-header">
                        <span class="author-name">👤 <%= item.author %></span>
                        <span class="cat-badge">أخبار المغتربين</span>
                    </div>
                    <h3 class="post-title"><%= item.title %></h3>
                    <p class="post-text"><%= item.content %></p>
                    <% if (item.image) { %><img src="<%= item.image %>" class="post-img"><% } %>
                </div>
            <% }); %>
        </div>

        <div id="screen-meeting" class="app-screen">
            <div class="meeting-header-card">
                <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:8px;">
                    <span style="color:var(--gold); font-weight:bold; font-size:1.05em;">🎙️ غرفة اجتماع القرية</span>
                    <span id="voiceHardwareStatus" style="font-size:0.75em; color:#6ef2be;">الميكروفون: جاهز</span>
                </div>
                <p id="meetingTopicText" style="margin:0 0 10px; font-size:0.9em; color:var(--text-dim);"><%= meeting.topic %></p>
                <div style="display:flex; gap:8px;">
                    <button type="button" class="mini-btn gold" onclick="meetingAction('join')">دخول الاجتماع</button>
                    <button type="button" class="mini-btn danger" onclick="meetingAction('leave')">مغادرة</button>
                    <button type="button" class="mini-btn" onclick="enableBrowserMic()">🎧 تفعيل صوت الهاتف</button>
                </div>
            </div>

            <div class="mics-grid" id="micsGridContainer"></div>

            <div class="rect-card">
                <h3 style="margin-top:0; font-size:0.95em; color:#ffe69c;">👥 الحضور في الغرفة (<span id="attendeesCount">0</span>)</h3>
                <p style="font-size:0.78em; color:var(--text-dim); margin-top:0;">
                    * المتواجد في <strong>مايك 1</strong> يملك صلاحية دعوة أي حاضر للمايك وقفل أو فتح المايكات.
                </p>
                <div class="attendees-list" id="attendeesListContainer"></div>
            </div>
        </div>

        <div id="screen-publish" class="app-screen">
            <div class="rect-card expat-border">
                <h3 style="margin-top:0; color:var(--gold); font-size:1em;">1. توثيق الهوية (إلزامي للنشر والاجتماع)</h3>
                <input type="text" id="regName" placeholder="اكتب اسمك الكامل (مثال: محمد النفيعابي)">
                <select id="regRole">
                    <option value="داخل العزازة النفيعاب">داخل العزازة النفيعاب</option>
                    <option value="مغترب">مغترب</option>
                    <option value="إدارة / لجنة القرية">إدارة / لجنة القرية</option>
                </select>
                <button type="button" class="btn-gold" onclick="saveIdentity()">حفظ وتوثيق اسمي</button>
            </div>

            <div class="rect-card">
                <h3 style="margin-top:0; color:#6ef2be; font-size:1em;">2. إنشاء منشور جديد (يظهر للجميع في الرئيسية)</h3>
                <form action="/add-post" method="POST" enctype="multipart/form-data" onsubmit="return validateAndAttachAuthor()">
                    <input type="hidden" name="author" id="hiddenPostAuthor">
                    <select name="category" id="postCategorySelect" onchange="toggleNafeerFields()">
                        <option value="جديد القرية">جديد القرية</option>
                        <option value="النفير">النفير</option>
                        <option value="أخبار المغتربين">أخبار المغتربين</option>
                    </select>

                    <div id="nafeerExtraFields" style="display:none;">
                        <select name="nafeerNeed">
                            <option value="">-- اختر نوع الاحتياج للنفير --</option>
                            <option value="جهد ميداني ومشاركة">جهد ميداني ومشاركة</option>
                            <option value="دعم مادي">دعم مادي</option>
                            <option value="معدات ومواد">معدات ومواد</option>
                            <option value="اجتماع تشاوري">اجتماع تشاوري</option>
                        </select>
                        <select name="nafeerStatus">
                            <option value="مفتوح الآن">حالة النفير: مفتوح الآن</option>
                            <option value="قيد التنفيذ">حالة النفير: قيد التنفيذ</option>
                            <option value="مكتمل">حالة النفير: مكتمل</option>
                        </select>
                    </div>

                    <input type="text" name="title" placeholder="عنوان الخبر أو النفير" required>
                    <textarea name="content" rows="4" placeholder="اكتب التفاصيل هنا..." required></textarea>
                    <label style="display:block; font-size:0.85em; color:var(--text-dim); margin-bottom:5px;">إرفاق صورة من الاستوديو (اختياري):</label>
                    <input type="file" name="image" accept="image/*">
                    <button type="submit" class="btn-primary">نشر للجميع في الرئيسية</button>
                </form>
            </div>
        </div>

    </div>

    <div class="bottom-nav">
        <button class="nav-tab active" onclick="switchTab('home', this)">
            <span class="nav-icon">🏠</span>
            <span>الرئيسية</span>
        </button>
        <button class="nav-tab" onclick="switchTab('nafeer', this)">
            <span class="nav-icon">🤝</span>
            <span>النفير</span>
        </button>
        <button class="nav-tab" onclick="switchTab('expats', this)">
            <span class="nav-icon">✈️</span>
            <span>المغتربين</span>
        </button>
        <button class="nav-tab" onclick="switchTab('meeting', this)">
            <span class="nav-icon">🎙️</span>
            <span>اجتماع</span>
        </button>
        <button class="nav-tab" onclick="switchTab('publish', this)">
            <span class="nav-icon">➕</span>
            <span>نشر / هويتي</span>
        </button>
    </div>

    <script>
        let localAudioStream = null;

        function switchTab(screenName, btnElement) {
            document.querySelectorAll('.app-screen').forEach(s => s.classList.remove('active'));
            document.querySelectorAll('.nav-tab').forEach(t => t.classList.remove('active'));
            document.getElementById('screen-' + screenName).classList.add('active');
            btnElement.classList.add('active');
            window.scrollTo(0, 0);
            if (screenName === 'meeting') refreshMeetingState();
        }

        function toggleBox(id) {
            const box = document.getElementById(id);
            box.style.display = (box.style.display === 'block') ? 'none' : 'block';
        }

        function toggleNafeerFields() {
            const cat = document.getElementById('postCategorySelect').value;
            document.getElementById('nafeerExtraFields').style.display = (cat === 'النفير') ? 'block' : 'none';
        }

        function filterFeedPosts() {
            const q = document.getElementById('feedSearchInput').value.trim().toLowerCase();
            document.querySelectorAll('.feed-item').forEach(card => {
                const text = card.getAttribute('data-search') || '';
                card.style.display = text.includes(q) ? 'block' : 'none';
            });
        }

        function getCurrentUserLabel() {
            const name = localStorage.getItem('azaza_user_name') || '';
            const role = localStorage.getItem('azaza_user_role') || '';
            return name ? `${name} (${role})` : '';
        }

        function updateUIIdentity() {
            const name = localStorage.getItem('azaza_user_name');
            const role = localStorage.getItem('azaza_user_role');
            if (name) {
                document.getElementById('regName').value = name;
                document.getElementById('regRole').value = role || 'داخل العزازة النفيعاب';
                document.querySelectorAll('.auto-author-input').forEach(inp => {
                    inp.value = `${name} (${role})`;
                });
            }
        }

        function saveIdentity() {
            const name = document.getElementById('regName').value.trim();
            const role = document.getElementById('regRole').value;
            if (!name) {
                alert('يرجى كتابة اسمك الكامل أولاً.');
                return;
            }
            localStorage.setItem('azaza_user_name', name);
            localStorage.setItem('azaza_user_role', role);
            updateUIIdentity();
            alert('تم توثيق اسمك بنجاح: ' + name);
        }

        function validateAndAttachAuthor() {
            const name = localStorage.getItem('azaza_user_name');
            const role = localStorage.getItem('azaza_user_role');
            if (!name) {
                alert('تنبيه: يجب تسجيل اسمك في الخانة رقم (1) بالأعلى قبل النشر.');
                document.getElementById('regName').focus();
                return false;
            }
            document.getElementById('hiddenPostAuthor').value = `${name} - ${role}`;
            return true;
        }

        function fillCommentAuthor(form) {
            const label = getCurrentUserLabel();
            const input = form.querySelector('.auto-author-input');
            if (!input.value.trim() && label) {
                input.value = label;
            }
            return true;
        }

        async function enableBrowserMic() {
            try {
                if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
                    alert('المتصفح يتطلب فتح الرابط عبر HTTPS أو localhost لتشغيل الميكروفون الفعلي.');
                    return;
                }
                localAudioStream = await navigator.mediaDevices.getUserMedia({ audio: true });
                document.getElementById('voiceHardwareStatus').textContent = 'الميكروفون: مفعل 🔴';
            } catch (e) {
                alert('تعذر الوصول إلى ميكروفون الهاتف. تأكد من منح إذن الميكروفون للمتصفح.');
            }
        }

        async function meetingAction(action, slot = null, targetUser = null) {
            const userLabel = getCurrentUserLabel();
            if (!userLabel) {
                alert('يرجى تسجيل اسمك أولاً من تبويب "نشر / هويتي" للدخول إلى غرفة الاجتماع.');
                return;
            }
            const res = await fetch('/api/meeting/action', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ action, userName: userLabel, slot, targetUser })
            });
            const data = await res.json();
            renderMeeting(data);
        }

        async function refreshMeetingState() {
            try {
                const res = await fetch('/api/meeting');
                const data = await res.json();
                renderMeeting(data);
            } catch (e) {}
        }

        function renderMeeting(state) {
            const currentUser = getCurrentUserLabel();
            const isHost = state.mics[0] && state.mics[0].holder === currentUser;

            document.getElementById('meetingTopicText').textContent = state.topic;
            document.getElementById('attendeesCount').textContent = state.attendees.length;

            const grid = document.getElementById('micsGridContainer');
            grid.innerHTML = '';
            state.mics.forEach(mic => {
                const isMine = mic.holder === currentUser;
                const cardClass = [
                    'mic-slot-card',
                    mic.slot === 1 ? 'slot-host' : '',
                    mic.holder ? 'occupied' : '',
                    mic.locked ? 'locked' : ''
                ].join(' ');

                let icon = '🎙️';
                if (mic.locked) icon = '🔒';
                else if (mic.holder && mic.muted) icon = '🔇';
                else if (mic.holder) icon = '🗣️';

                let controlsHtml = '';
                if (!mic.locked && !mic.holder) {
                    controlsHtml += `<button class="mini-btn gold" onclick="meetingAction('take_mic', ${mic.slot})">صعود للمايك</button>`;
                }
                if (isMine || (isHost && mic.holder)) {
                    controlsHtml += `<button class="mini-btn" onclick="meetingAction('toggle_mute', ${mic.slot})">${mic.muted ? 'فتح الصوت' : 'كتم'}</button>`;
                    controlsHtml += `<button class="mini-btn danger" onclick="meetingAction('drop_mic', ${mic.slot})">نزول</button>`;
                }
                if (isHost && mic.slot !== 1) {
                    controlsHtml += `<button class="mini-btn ${mic.locked ? 'gold' : 'danger'}" onclick="meetingAction('toggle_lock', ${mic.slot})">${mic.locked ? 'فتح المايك' : 'قفل المايك'}</button>`;
                }

                grid.innerHTML += `
                    <div class="${cardClass}">
                        <div style="font-size:0.75em; color:var(--gold); font-weight:bold; margin-bottom:5px;">
                            مايك ${mic.slot} ${mic.slot === 1 ? '(مدير الجلسة)' : ''}
                        </div>
                        <div class="mic-circle">${icon}</div>
                        <div style="font-size:0.85em; font-weight:bold; color:#fff;">
                            ${mic.locked ? 'مايك مقفل' : (mic.holder || 'شاغر')}
                        </div>
                        <div class="mic-controls">${controlsHtml}</div>
                    </div>
                `;
            });

            const list = document.getElementById('attendeesListContainer');
            list.innerHTML = '';
            if (state.attendees.length === 0) {
                list.innerHTML = '<span style="font-size:0.82em; color:var(--text-dim);">لا يوجد حضور في الغرفة حالياً. اضغط "دخول الاجتماع".</span>';
            } else {
                state.attendees.forEach(person => {
                    const alreadyOnMic = state.mics.some(m => m.holder === person);
                    let inviteBtn = '';
                    if (isHost && !alreadyOnMic) {
                        const freeMic = state.mics.find(m => !m.locked && !m.holder);
                        if (freeMic) {
                            inviteBtn = `<button class="mini-btn gold" onclick="meetingAction('invite_mic', ${freeMic.slot}, '${person.replace(/'/g, "\\'")}')">دعوة لمايك ${freeMic.slot}</button>`;
                        }
                    }
                    list.innerHTML += `
                        <div class="attendee-badge">
                            <span>👤 ${person}</span>
                            ${inviteBtn}
                        </div>
                    `;
                });
            }
        }

        updateUIIdentity();
        refreshMeetingState();
        setInterval(refreshMeetingState, 4000);
    
<script src="/socket.io/socket.io.js"></script>
<script>
(function() {
  if (window.__azazaVoiceInit) return;
  window.__azazaVoiceInit = true;

  const voiceSocket = typeof io === "function" ? io() : null;
  const rtcConfig = {
    iceServers: [
      { urls: "stun:stun.l.google.com:19302" },
      { urls: "stun:stun1.l.google.com:19302" }
    ]
  };

  let peerConnections = {};
  let remoteAudios = {};
  let isBroadcasting = false;

  function ensureRemoteAudio(peerId) {
    if (!remoteAudios[peerId]) {
      const audio = document.createElement("audio");
      audio.autoplay = true;
      audio.playsInline = true;
      audio.id = "remote-audio-" + peerId;
      document.body.appendChild(audio);
      remoteAudios[peerId] = audio;
    }
    return remoteAudios[peerId];
  }

  function createPeer(peerId, initiator) {
    if (peerConnections[peerId]) return peerConnections[peerId];
    const pc = new RTCPeerConnection(rtcConfig);
    peerConnections[peerId] = pc;

    if (window.localAudioStream) {
      window.localAudioStream.getTracks().forEach(track => {
        pc.addTrack(track, window.localAudioStream);
      });
    }

    pc.onicecandidate = (event) => {
      if (event.candidate && voiceSocket) {
        voiceSocket.emit("voice_ice", {
          to: peerId,
          candidate: event.candidate
        });
      }
    };

    pc.ontrack = (event) => {
      const audioEl = ensureRemoteAudio(peerId);
      if (event.streams && event.streams[0]) {
        audioEl.srcObject = event.streams[0];
        audioEl.play().catch(() => {});
      }
    };

    pc.onconnectionstatechange = () => {
      if (["disconnected", "failed", "closed"].includes(pc.connectionState)) {
        closePeer(peerId);
      }
    };

    if (initiator && voiceSocket) {
      pc.createOffer()
        .then(offer => pc.setLocalDescription(offer).then(() => offer))
        .then(offer => {
          voiceSocket.emit("voice_offer", {
            to: peerId,
            offer: offer,
            userName: (typeof getCurrentUserLabel === "function" ? getCurrentUserLabel() : "مستخدم")
          });
        })
        .catch(() => {});
    }

    return pc;
  }

  function closePeer(peerId) {
    if (peerConnections[peerId]) {
      try { peerConnections[peerId].close(); } catch (e) {}
      delete peerConnections[peerId];
    }
    if (remoteAudios[peerId]) {
      try { remoteAudios[peerId].remove(); } catch (e) {}
      delete remoteAudios[peerId];
    }
  }

  async function startVoiceBroadcast() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      alert("المتصفح لا يدعم الوصول إلى الميكروفون.");
      return false;
    }
    try {
      if (!window.localAudioStream) {
        window.localAudioStream = await navigator.mediaDevices.getUserMedia({ audio: true, video: false });
      }
      window.localAudioStream.getAudioTracks().forEach(t => t.enabled = true);
      isBroadcasting = true;

      const statusEl = document.getElementById("voiceHardwareStatus");
      if (statusEl) statusEl.textContent = "الميكروفون مفعل (بث مباشر) 🟢";

      if (voiceSocket) {
        voiceSocket.emit("voice_broadcaster_ready", {
          userName: (typeof getCurrentUserLabel === "function" ? getCurrentUserLabel() : "مستخدم")
        });
      }
      return true;
    } catch (err) {
      alert("تعذر الوصول للميكروفون. يرجى السماح بإذن الميكروفون من الإعدادات.");
      return false;
    }
  }

  function stopVoiceBroadcast() {
    isBroadcasting = false;
    if (window.localAudioStream) {
      window.localAudioStream.getAudioTracks().forEach(t => t.enabled = false);
    }
    if (voiceSocket) {
      voiceSocket.emit("voice_stop");
    }
    const statusEl = document.getElementById("voiceHardwareStatus");
    if (statusEl) statusEl.textContent = "الميكروفون متوقف 🔴";
  }

  const origEnableMic = window.enableBrowserMic;
  window.enableBrowserMic = async function() {
    if (typeof origEnableMic === "function") {
      try { await origEnableMic(); } catch (e) {}
    }
    return await startVoiceBroadcast();
  };

  if (voiceSocket) {
    voiceSocket.on("voice_broadcaster_ready", (info) => {
      const broadcasterId = info && (info.broadcasterId || info.from || info.id);
      if (broadcasterId && broadcasterId !== voiceSocket.id) {
        ensureRemoteAudio(broadcasterId);
      }
    });

    voiceSocket.on("voice_offer", async ({ from, offer }) => {
      if (!from || !offer) return;
      const pc = createPeer(from, false);
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(offer));
        const answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        voiceSocket.emit("voice_answer", { to: from, answer: answer });
      } catch (e) {}
    });

    voiceSocket.on("voice_answer", async ({ from, answer }) => {
      if (!from || !answer || !peerConnections[from]) return;
      try {
        await peerConnections[from].setRemoteDescription(new RTCSessionDescription(answer));
      } catch (e) {}
    });

    voiceSocket.on("voice_ice", async ({ from, candidate }) => {
      if (!from || !candidate) return;
      const pc = peerConnections[from] || createPeer(from, false);
      try {
        await pc.addIceCandidate(new RTCIceCandidate(candidate));
      } catch (e) {}
    });

    voiceSocket.on("voice_stop", ({ broadcasterId }) => {
      if (broadcasterId) closePeer(broadcasterId);
    });
  }

  const origMeetingAction = window.meetingAction;
  if (typeof origMeetingAction === "function") {
    window.meetingAction = async function(action, slot, target) {
      if (action === "take_mic" || action === "join_mic" || action === "speak") {
        await startVoiceBroadcast();
      } else if (action === "leave_mic" || action === "down_mic") {
        stopVoiceBroadcast();
      }
      return origMeetingAction.apply(this, arguments);
    };
  }
})();
</script>


<script>
(function() {
  if (window.__azazaNavFix) return;
  window.__azazaNavFix = true;

  function fallbackSwitch(index, btn) {
    const navButtons = Array.from(document.querySelectorAll(".bottom-nav button, .bottom-nav .nav-item, .bottom-nav a"));
    navButtons.forEach(b => b.classList.remove("active"));
    if (btn) btn.classList.add("active");

    const screens = Array.from(document.querySelectorAll("[id^='screen-'], .tab-screen, .page-section, main > section"));
    if (screens.length > index) {
      screens.forEach((s, idx) => {
        s.style.display = (idx === index) ? "block" : "none";
      });
    }
  }

  function bindBottomNav() {
    const nav = document.querySelector(".bottom-nav");
    if (!nav) return;
    const buttons = Array.from(nav.querySelectorAll("button, .nav-item, a, div[onclick]"));
    buttons.forEach((btn, idx) => {
      btn.style.pointerEvents = "auto";
      btn.style.cursor = "pointer";
      btn.addEventListener("click", function(e) {
        if (typeof window.switchTab === "function") {
          try {
            const targetScreen = btn.dataset.screen || btn.dataset.tab || "";
            if (targetScreen) {
              window.switchTab(targetScreen, btn);
              return;
            }
          } catch (err) {}
        }
        fallbackSwitch(idx, btn);
      }, false);
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindBottomNav);
  } else {
    bindBottomNav();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaMicsUiFix) return;
  window.__azazaMicsUiFix = true;

  const micSocket = typeof io === "function" ? io() : null;
  let joinedRoom = false;
  let fallbackMics = [
    { slot: 1, label: "مايك 1 (المشرف)", holder: null, locked: false },
    { slot: 2, label: "مايك 2", holder: null, locked: false },
    { slot: 3, label: "مايك 3", holder: null, locked: false },
    { slot: 4, label: "مايك 4", holder: null, locked: false },
    { slot: 5, label: "مايك 5", holder: null, locked: false }
  ];
  let fallbackAttendees = [];

  function getUserNameSafe() {
    if (typeof currentUser === "string" && currentUser.trim()) return currentUser.trim();
    if (typeof getCurrentUserLabel === "function") {
      try {
        const v = getCurrentUserLabel();
        if (v) return String(v);
      } catch (e) {}
    }
    const saved = localStorage.getItem("azazaUserName") || localStorage.getItem("userName");
    return saved && saved.trim() ? saved.trim() : "عضو القرية";
  }

  function renderMicsGrid(micsArr) {
    const grid = document.getElementById("micsGridContainer");
    if (!grid) return;
    const list = Array.isArray(micsArr) && micsArr.length ? micsArr : fallbackMics;
    grid.innerHTML = "";
    list.forEach((mic, idx) => {
      const slotNum = mic.slot || (idx + 1);
      const isHost = slotNum === 1;
      const holderName = mic.holder || "";
      const card = document.createElement("div");
      card.className = "mic-slot-card" + (isHost ? " slot-host" : "") + (holderName ? " occupied" : "");
      card.style.cssText = "border:1px solid #2d6a4f;border-radius:10px;padding:10px;margin:6px 0;background:#102a21;color:#fff;display:flex;justify-content:space-between;align-items:center;";

      const info = document.createElement("div");
      info.innerHTML = "<strong>🎙️ " + (mic.label || ("مايك " + slotNum)) + "</strong><div style='font-size:12px;opacity:.85'>" + (holderName ? ("المتحدث: " + holderName) : "متاح") + "</div>";

      const btn = document.createElement("button");
      btn.type = "button";
      btn.textContent = holderName === getUserNameSafe() ? "ترك المايك" : "أخذ المايك";
      btn.style.cssText = "padding:6px 12px;border-radius:8px;border:none;cursor:pointer;background:#d4a017;color:#111;font-weight:bold;";
      btn.onclick = async function() {
        const me = getUserNameSafe();
        const taking = holderName !== me;
        if (taking && typeof window.enableBrowserMic === "function") {
          try { await window.enableBrowserMic(); } catch (e) {}
        }
        mic.holder = taking ? me : null;
        if (micSocket) {
          micSocket.emit(taking ? "take_mic" : "leave_mic", { slot: slotNum, userName: me });
        }
        renderMicsGrid(list);
      };

      card.appendChild(info);
      card.appendChild(btn);
      grid.appendChild(card);
    });
  }

  function renderAttendeesSafe(listArr) {
    const container = document.getElementById("attendeesListContainer");
    const countEl = document.getElementById("attendeesCount");
    const arr = Array.isArray(listArr) ? listArr : fallbackAttendees;
    if (countEl) countEl.textContent = arr.length;
    if (!container) return;
    if (!arr.length) {
      container.innerHTML = "<div style='opacity:.75;padding:6px'>لا يوجد حضور في الغرفة حالياً</div>";
      return;
    }
    container.innerHTML = arr.map(p => "<div class='attendee-badge' style='padding:4px 8px;margin:4px 0;background:#14362a;border-radius:6px'>👤 " + p + "</div>").join("");
  }

  async function handleJoinMeeting() {
    const me = getUserNameSafe();
    joinedRoom = true;
    if (!fallbackAttendees.includes(me)) fallbackAttendees.push(me);
    renderAttendeesSafe(fallbackAttendees);
    renderMicsGrid(fallbackMics);

    if (typeof window.enableBrowserMic === "function") {
      try { await window.enableBrowserMic(); } catch (e) {}
    }

    if (micSocket) {
      micSocket.emit("join_meeting", { userName: me });
    }
    try {
      await fetch("/api/meeting/join", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ userName: me })
      });
    } catch (e) {}
  }

  async function handleLeaveMeeting() {
    const me = getUserNameSafe();
    joinedRoom = false;
    fallbackAttendees = fallbackAttendees.filter(x => x !== me);
    fallbackMics.forEach(m => { if (m.holder === me) m.holder = null; });
    renderAttendeesSafe(fallbackAttendees);
    renderMicsGrid(fallbackMics);

    if (micSocket) {
      micSocket.emit("leave_meeting", { userName: me });
    }
    try {
      await fetch("/api/meeting/leave", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ userName: me })
      });
    } catch (e) {}
  }

  function bindMeetingButtons() {
    const allButtons = Array.from(document.querySelectorAll("button, a, div[role='button']"));
    allButtons.forEach(el => {
      const txt = (el.textContent || "").trim();
      if (txt.includes("دخول الاجتماع") && !el.dataset.azazaBound) {
        el.dataset.azazaBound = "1";
        el.style.pointerEvents = "auto";
        el.style.cursor = "pointer";
        el.addEventListener("click", function(ev) {
          ev.preventDefault();
          handleJoinMeeting();
        });
      } else if (txt.includes("مغادرة") && !el.dataset.azazaBound) {
        el.dataset.azazaBound = "1";
        el.style.pointerEvents = "auto";
        el.style.cursor = "pointer";
        el.addEventListener("click", function(ev) {
          ev.preventDefault();
          handleLeaveMeeting();
        });
      } else if (txt.includes("تفعيل صوت الهاتف") && !el.dataset.azazaBound) {
        el.dataset.azazaBound = "1";
        el.style.pointerEvents = "auto";
        el.style.cursor = "pointer";
        el.addEventListener("click", async function(ev) {
          ev.preventDefault();
          if (typeof window.enableBrowserMic === "function") {
            await window.enableBrowserMic();
          }
          document.querySelectorAll("audio").forEach(a => { a.muted = false; a.play().catch(() => {}); });
        });
      }
    });

    const grid = document.getElementById("micsGridContainer");
    if (grid && !grid.children.length) {
      renderMicsGrid(fallbackMics);
      renderAttendeesSafe(fallbackAttendees);
    }
  }

  if (micSocket) {
    micSocket.on("meeting_state", (st) => {
      if (!st) return;
      if (Array.isArray(st.mics)) {
        fallbackMics = st.mics;
        renderMicsGrid(fallbackMics);
      }
      if (Array.isArray(st.attendees)) {
        fallbackAttendees = st.attendees;
        renderAttendeesSafe(fallbackAttendees);
      }
    });
  }

  const origRefresh = window.refreshMeetingState;
  if (typeof origRefresh === "function") {
    window.refreshMeetingState = async function() {
      try { await origRefresh.apply(this, arguments); } catch (e) {}
      const grid = document.getElementById("micsGridContainer");
      if (grid && !grid.children.length) {
        renderMicsGrid(fallbackMics);
        renderAttendeesSafe(fallbackAttendees);
      }
    };
  }

  setInterval(bindMeetingButtons, 1500);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindMeetingButtons);
  } else {
    bindMeetingButtons();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaVerifyFix) return;
  window.__azazaVerifyFix = true;

  function findVerifyButton() {
    const btns = Array.from(document.querySelectorAll("button, input[type='submit'], a"));
    return btns.find(b => ((b.textContent || b.value || "").includes("حفظ وتوثيق اسمي")));
  }

  function getInputsNearVerify(btn) {
    let container = btn.closest("section, form, div") || document.body;
    for (let i = 0; i < 4 && container && container.parentElement; i++) {
      const hasInput = container.querySelector("input[type='text'], input:not([type]), select");
      if (hasInput && (container.textContent || "").includes("توثيق الهوية")) break;
      container = container.parentElement;
    }
    const textInputs = Array.from(container.querySelectorAll("input[type='text'], input:not([type])"));
    const selects = Array.from(container.querySelectorAll("select"));
    return { container, textInputs, selects };
  }

  function showVerifyStatus(container, msg, ok) {
    let badge = document.getElementById("azazaVerifyStatusMsg");
    if (!badge) {
      badge = document.createElement("div");
      badge.id = "azazaVerifyStatusMsg";
      badge.style.cssText = "margin-top:8px;padding:8px 10px;border-radius:8px;font-size:12px;font-weight:bold;";
      container.appendChild(badge);
    }
    badge.textContent = msg;
    badge.style.background = ok ? "#1b4332" : "#590d22";
    badge.style.color = ok ? "#d8f3dc" : "#ffb3c1";
    badge.style.border = ok ? "1px solid #52b788" : "1px solid #ff758f";
  }

  async function handleVerifySubmit(btn, ev) {
    if (ev) {
      ev.preventDefault();
      ev.stopPropagation();
    }
    const { container, textInputs, selects } = getInputsNearVerify(btn);
    const nameInput = textInputs[0];
    const placeSelect = selects[0];
    const userName = (nameInput && nameInput.value ? nameInput.value : "").trim();
    const region = (placeSelect && placeSelect.value ? placeSelect.value : "داخل العزازة النفيعاب").trim();

    if (!userName) {
      showVerifyStatus(container, "⚠️ اكتب اسمك أولاً قبل الضغط على حفظ وتوثيق اسمي.", false);
      if (nameInput) nameInput.focus();
      return;
    }

    localStorage.setItem("azazaUserName", userName);
    localStorage.setItem("userName", userName);
    localStorage.setItem("azazaRegion", region);
    localStorage.setItem("azazaVerified", "1");
    window.currentUser = userName;

    const verifySock = typeof io === "function" ? io() : null;
    if (verifySock) {
      verifySock.emit("verify_user", { userName, region });
    }

    try {
      await fetch("/api/verify", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ userName, region })
      });
    } catch (e) {}

    showVerifyStatus(container, "✅ تم توثيق الاسم: " + userName + " (" + region + ")", true);
    btn.textContent = "تم التوثيق ✓ (" + userName + ")";
    setTimeout(() => {
      if (btn) btn.textContent = "حفظ وتوثيق اسمي";
    }, 3000);
  }

  function bindVerifyButton() {
    const btn = findVerifyButton();
    if (!btn || btn.dataset.azazaVerifyBound) return;
    btn.dataset.azazaVerifyBound = "1";
    btn.style.pointerEvents = "auto";
    btn.style.cursor = "pointer";

    const savedName = localStorage.getItem("azazaUserName") || localStorage.getItem("userName");
    const savedRegion = localStorage.getItem("azazaRegion");
    if (savedName) {
      const { textInputs, selects } = getInputsNearVerify(btn);
      if (textInputs[0] && !textInputs[0].value) textInputs[0].value = savedName;
      if (selects[0] && savedRegion) {
        const opt = Array.from(selects[0].options).find(o => o.value === savedRegion || o.text === savedRegion);
        if (opt) selects[0].value = opt.value;
      }
      window.currentUser = savedName;
    }

    btn.addEventListener("click", (ev) => handleVerifySubmit(btn, ev), true);
  }

  setInterval(bindVerifyButton, 1000);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindVerifyButton);
  } else {
    bindVerifyButton();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaPublishFix) return;
  window.__azazaPublishFix = true;

  function findPublishSection() {
    const headings = Array.from(document.querySelectorAll("h1, h2, h3, h4, div, section, form"));
    const sec = headings.find(el => (el.textContent || "").includes("2. إنشاء منشور جديد"));
    const root = sec ? (sec.closest("section, form, div") || sec) : document.body;
    const btn = Array.from(root.querySelectorAll("button, input[type='submit']")).find(b => {
      const t = (b.textContent || b.value || "").trim();
      return t.includes("نشر") || t.includes("إرسال") || t.includes("إضافة");
    });
    return { root, btn };
  }

  function showPublishStatus(root, msg, ok) {
    let badge = document.getElementById("azazaPublishStatusMsg");
    if (!badge) {
      badge = document.createElement("div");
      badge.id = "azazaPublishStatusMsg";
      badge.style.cssText = "margin-top:8px;padding:8px 10px;border-radius:8px;font-size:12px;font-weight:bold;";
      root.appendChild(badge);
    }
    badge.textContent = msg;
    badge.style.background = ok ? "#1b4332" : "#590d22";
    badge.style.color = ok ? "#d8f3dc" : "#ffb3c1";
    badge.style.border = ok ? "1px solid #52b788" : "1px solid #ff758f";
  }

  async function handlePublish(root, btn, ev) {
    if (ev) {
      ev.preventDefault();
      ev.stopPropagation();
    }

    const selectEl = root.querySelector("select");
    const inputs = Array.from(root.querySelectorAll("input[type='text'], input:not([type])"));
    const titleInput = inputs.find(i => (i.placeholder || "").includes("عنوان")) || inputs[0];
    const textarea = root.querySelector("textarea");

    const category = (selectEl && selectEl.value ? selectEl.value : "جديد القرية").trim();
    const title = (titleInput && titleInput.value ? titleInput.value : "").trim();
    const details = (textarea && textarea.value ? textarea.value : "").trim();
    const author = (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();

    if (!title && !details) {
      showPublishStatus(root, "⚠️ اكتب عنوان المنشور أو التفاصيل أولاً قبل النشر.", false);
      return;
    }

    const payload = {
      author,
      category,
      title: title || category,
      content: details || title,
      nafeerNeed: category.includes("نفير") ? (title || details) : ""
    };

    try {
      const res = await fetch("/add-post", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload)
      });

      if (res.ok) {
        if (titleInput) titleInput.value = "";
        if (textarea) textarea.value = "";
        showPublishStatus(root, "✅ تم نشر المنشور بنجاح وسيظهر في الرئيسية.", true);
        const pubSock = typeof io === "function" ? io() : null;
        if (pubSock) pubSock.emit("new_post", payload);
        return;
      }
    } catch (e) {}

    const form = root.querySelector("form") || btn.closest("form");
    if (form) {
      form.submit();
      return;
    }

    showPublishStatus(root, "⚠️ تعذر إرسال المنشور، تأكد من الاتصال بالسيرفر وحاول مرة أخرى.", false);
  }

  function bindPublishButton() {
    const { root, btn } = findPublishSection();
    if (!btn || btn.dataset.azazaPublishBound) return;
    btn.dataset.azazaPublishBound = "1";
    btn.style.pointerEvents = "auto";
    btn.style.cursor = "pointer";
    btn.addEventListener("click", (ev) => handlePublish(root, btn, ev), true);

    const form = root.querySelector("form") || btn.closest("form");
    if (form && !form.dataset.azazaPublishFormBound) {
      form.dataset.azazaPublishFormBound = "1";
      form.addEventListener("submit", (ev) => handlePublish(root, btn, ev), true);
    }
  }

  setInterval(bindPublishButton, 1000);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindPublishButton);
  } else {
    bindPublishButton();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaCommentsStickyName) return;
  window.__azazaCommentsStickyName = true;

  function getSavedName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      ""
    ).trim();
  }

  function getSavedRegion() {
    return (localStorage.getItem("azazaRegion") || "داخل العزازة النفيعاب").trim();
  }

  function applyStickyIdentity() {
    const savedName = getSavedName();
    const savedRegion = getSavedRegion();
    if (!savedName) return;

    window.currentUser = savedName;
    if (!localStorage.getItem("azazaUserName")) localStorage.setItem("azazaUserName", savedName);
    if (!localStorage.getItem("userName")) localStorage.setItem("userName", savedName);

    const verifyBtn = Array.from(document.querySelectorAll("button, input[type='submit'], a")).find(
      b => ((b.textContent || b.value || "").includes("حفظ وتوثيق اسمي"))
    );
    if (verifyBtn) {
      let box = verifyBtn.closest("section, form, div") || document.body;
      for (let i = 0; i < 4 && box && box.parentElement; i++) {
        if (box.querySelector("input[type='text'], input:not([type]), select") && (box.textContent || "").includes("توثيق الهوية")) break;
        box = box.parentElement;
      }
      const nameInput = box.querySelector("input[type='text'], input:not([type])");
      const regionSelect = box.querySelector("select");
      if (nameInput && !nameInput.value.trim()) {
        nameInput.value = savedName;
      }
      if (regionSelect && savedRegion) {
        const opt = Array.from(regionSelect.options).find(o => o.value === savedRegion || o.text === savedRegion);
        if (opt) regionSelect.value = opt.value;
      }
      let badge = document.getElementById("azazaStickyIdentityBadge");
      if (!badge) {
        badge = document.createElement("div");
        badge.id = "azazaStickyIdentityBadge";
        badge.style.cssText = "margin-bottom:8px;padding:6px 10px;border-radius:8px;background:#1b4332;border:1px solid #52b788;color:#d8f3dc;font-size:12px;font-weight:bold;";
        box.insertBefore(badge, box.firstChild);
      }
      badge.textContent = "👤 الاسم الثابت المسجل: " + savedName + " (" + savedRegion + ")";
    }
  }

  function ensureCommentBox(card, idx) {
    let box = card.querySelector(".azaza-comment-box");
    if (!box) {
      box = document.createElement("div");
      box.className = "azaza-comment-box";
      box.style.cssText = "margin-top:10px;padding:10px;border-radius:10px;background:#0d221b;border:1px solid #2d6a4f;";
      box.innerHTML = `
        <div class="azaza-comments-list" style="display:flex;flex-direction:column;gap:6px;margin-bottom:8px;font-size:12px;color:#e9f5ee;"></div>
        <div style="display:flex;gap:6px;align-items:center;">
          <input type="text" class="azaza-comment-input" placeholder="اكتب تعليقك أو ردك هنا..." style="flex:1;padding:7px 10px;border-radius:8px;border:1px solid #40916c;background:#081611;color:#fff;font-size:12px;" />
          <button type="button" class="azaza-comment-send" style="padding:7px 12px;border-radius:8px;border:none;background:#d4a017;color:#111;font-weight:bold;cursor:pointer;font-size:12px;">إرسال</button>
        </div>
      `;
      card.appendChild(box);

      const input = box.querySelector(".azaza-comment-input");
      const sendBtn = box.querySelector(".azaza-comment-send");
      const list = box.querySelector(".azaza-comments-list");

      const postIdAttr = card.getAttribute("data-post-id") || card.getAttribute("data-id") || ("post_" + (idx + 1));

      async function submitComment() {
        const text = (input.value || "").trim();
        if (!text) {
          input.focus();
          return;
        }
        const author = getSavedName() || "عضو القرية";
        const item = document.createElement("div");
        item.style.cssText = "padding:6px 8px;border-radius:7px;background:#143629;border-right:3px solid #ffd166;";
        item.innerHTML = `<strong style="color:#ffd166;">${author}:</strong> <span>${text}</span>`;
        list.appendChild(item);
        input.value = "";

        const cSock = typeof io === "function" ? io() : null;
        if (cSock) {
          cSock.emit("add_comment", { postId: postIdAttr, author, text });
        }
        try {
          await fetch("/add-comment", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ postId: postIdAttr, author, comment: text, text })
          });
        } catch (e) {}
      }

      sendBtn.addEventListener("click", (ev) => {
        ev.preventDefault();
        ev.stopPropagation();
        submitComment();
      });
      input.addEventListener("keydown", (ev) => {
        if (ev.key === "Enter") {
          ev.preventDefault();
          submitComment();
        }
      });
    }
    return box;
  }

  function bindCommentButtons() {
    const buttons = Array.from(document.querySelectorAll("button, a")).filter(b =>
      ((b.textContent || "").includes("تعليق / رد رسمي") || (b.textContent || "").trim() === "تعليق")
    );

    buttons.forEach((btn, idx) => {
      if (btn.dataset.azazaCommentBound) return;
      btn.dataset.azazaCommentBound = "1";
      btn.style.pointerEvents = "auto";
      btn.style.cursor = "pointer";

      const card = btn.closest("article, .post-card, .card, section, div") || btn.parentElement;
      btn.addEventListener("click", (ev) => {
        ev.preventDefault();
        ev.stopPropagation();
        const box = ensureCommentBox(card, idx);
        const isHidden = box.style.display === "none";
        box.style.display = isHidden ? "block" : "block";
        const inp = box.querySelector(".azaza-comment-input");
        if (inp) inp.focus();
      }, true);
    });
  }

  setInterval(() => {
    applyStickyIdentity();
    bindCommentButtons();
  }, 1100);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      applyStickyIdentity();
      bindCommentButtons();
    });
  } else {
    applyStickyIdentity();
    bindCommentButtons();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaSendCommentFix) return;
  window.__azazaSendCommentFix = true;

  function getCommentAuthor() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();
  }

  function extractPostId(card) {
    let el = card;
    for (let i = 0; i < 4 && el; i++) {
      const pid = el.getAttribute("data-post-id") || el.getAttribute("data-id") || el.id || "";
      if (pid && !pid.startsWith("azaza")) {
        return pid.replace(/^post[-_]/i, "");
      }
      const hidden = el.querySelector("input[name='postId'], input[name='id']");
      if (hidden && hidden.value) return hidden.value;
      el = el.parentElement;
    }
    return "";
  }

  function renderCommentItem(container, author, text) {
    let list = container.querySelector(".azaza-live-comments-rendered");
    if (!list) {
      list = document.createElement("div");
      list.className = "azaza-live-comments-rendered";
      list.style.cssText = "margin-top:8px;display:flex;flex-direction:column;gap:6px;";
      container.appendChild(list);
    }
    const row = document.createElement("div");
    row.style.cssText = "padding:7px 10px;border-radius:8px;background:#143629;border-right:3px solid #ffd166;color:#f1faee;font-size:12px;";
    row.innerHTML = `<strong style="color:#ffd166;">${author}:</strong> <span>${text}</span>`;
    list.appendChild(row);
  }

  function bindAllSendCommentButtons() {
    const allBtns = Array.from(document.querySelectorAll("button, input[type='submit']"));
    allBtns.forEach((btn) => {
      if (btn.dataset.azazaSendBound) return;
      const txt = (btn.textContent || btn.value || "").trim();
      if (txt !== "إرسال" && !txt.includes("إرسال تعليق")) return;

      const card = btn.closest("article, .post-card, .card, section, div") || btn.parentElement;
      if (!card) return;
      const hasCommentContext =
        (card.textContent || "").includes("تعليق") ||
        (card.textContent || "").includes("أؤيد") ||
        (card.textContent || "").includes("تاريخ النشر");
      if (!hasCommentContext) return;

      btn.dataset.azazaSendBound = "1";
      btn.style.pointerEvents = "auto";
      btn.style.cursor = "pointer";

      btn.addEventListener("click", async function(ev) {
        const inp = card.querySelector("input[type='text'], input:not([type]), textarea");
        const commentText = (inp && inp.value ? inp.value : "").trim();
        if (!commentText) {
          if (inp) inp.focus();
          return;
        }

        ev.preventDefault();
        ev.stopPropagation();

        const author = getCommentAuthor();
        const postId = extractPostId(card);

        renderCommentItem(card, author, commentText);
        if (inp) inp.value = "";

        const sock = typeof io === "function" ? io() : null;
        if (sock) {
          sock.emit("add_comment", { postId, author, text: commentText, comment: commentText });
        }

        const endpoints = ["/add-comment", "/api/comments", "/api/comment"];
        for (const ep of endpoints) {
          try {
            const r = await fetch(ep, {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({ postId, id: postId, author, comment: commentText, text: commentText })
            });
            if (r.ok) break;
          } catch (e) {}
        }
      }, true);
    });
  }

  setInterval(bindAllSendCommentButtons, 800);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindAllSendCommentButtons);
  } else {
    bindAllSendCommentButtons();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaFullAudioCommentMicFix) return;
  window.__azazaFullAudioCommentMicFix = true;

  const sock = (typeof io === "function") ? io() : null;
  const myId = "u_" + Math.random().toString(36).slice(2, 9);

  function getUserName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();
  }

  let localAudioStream = null;
  const peers = {};
  const rtcConfig = {
    iceServers: [{ urls: "stun:stun.l.google.com:19302" }]
  };

  function ensureRemoteAudioEl(peerId) {
    let audio = document.getElementById("azazaRemoteAudio_" + peerId);
    if (!audio) {
      audio = document.createElement("audio");
      audio.id = "azazaRemoteAudio_" + peerId;
      audio.autoplay = true;
      audio.playsInline = true;
      audio.controls = false;
      document.body.appendChild(audio);
    }
    return audio;
  }

  function unlockAllAudios() {
    document.querySelectorAll("audio").forEach((a) => {
      a.muted = false;
      a.volume = 1.0;
      const p = a.play();
      if (p && typeof p.catch === "function") p.catch(() => {});
    });
  }

  async function enableVoiceStream() {
    unlockAllAudios();
    try {
      if (!localAudioStream && navigator.mediaDevices && navigator.mediaDevices.getUserMedia) {
        localAudioStream = await navigator.mediaDevices.getUserMedia({
          audio: {
            echoCancellation: true,
            noiseSuppression: true,
            autoGainControl: true
          },
          video: false
        });
        Object.values(peers).forEach((pc) => {
          localAudioStream.getTracks().forEach((track) => {
            try { pc.addTrack(track, localAudioStream); } catch (e) {}
          });
        });
      }
      if (typeof window.startLiveSoundWave === "function") {
        window.startLiveSoundWave(false);
      }
      return localAudioStream;
    } catch (err) {
      return null;
    }
  }

  function createPeer(remoteId, isInitiator) {
    if (!remoteId || remoteId === myId) return null;
    if (peers[remoteId]) return peers[remoteId];
    const pc = new RTCPeerConnection(rtcConfig);
    peers[remoteId] = pc;

    if (localAudioStream) {
      localAudioStream.getTracks().forEach((track) => {
        try { pc.addTrack(track, localAudioStream); } catch (e) {}
      });
    }

    pc.ontrack = (event) => {
      const audio = ensureRemoteAudioEl(remoteId);
      if (event.streams && event.streams[0]) {
        audio.srcObject = event.streams[0];
      } else {
        audio.srcObject = new MediaStream([event.track]);
      }
      unlockAllAudios();
    };

    pc.onicecandidate = (event) => {
      if (event.candidate && sock) {
        sock.emit("webrtc_ice", { from: myId, to: remoteId, candidate: event.candidate });
      }
    };

    if (isInitiator && sock) {
      pc.createOffer()
        .then((offer) => pc.setLocalDescription(offer).then(() => offer))
        .then((offer) => {
          sock.emit("webrtc_offer", { from: myId, to: remoteId, offer });
        })
        .catch(() => {});
    }

    return pc;
  }

  if (sock) {
    sock.on("webrtc_offer", async (data) => {
      if (!data || data.to !== myId) return;
      await enableVoiceStream();
      const pc = createPeer(data.from, false);
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.offer));
        const answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        sock.emit("webrtc_answer", { from: myId, to: data.from, answer });
      } catch (e) {}
    });

    sock.on("webrtc_answer", async (data) => {
      if (!data || data.to !== myId) return;
      const pc = peers[data.from];
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.answer));
      } catch (e) {}
    });

    sock.on("webrtc_ice", async (data) => {
      if (!data || data.to !== myId || !data.candidate) return;
      const pc = peers[data.from] || createPeer(data.from, false);
      if (!pc) return;
      try {
        await pc.addIceCandidate(new RTCIceCandidate(data.candidate));
      } catch (e) {}
    });

    sock.on("mic_slot_update", (data) => {
      if (data && data.speakerId && data.speakerId !== myId && data.active) {
        enableVoiceStream().then(() => createPeer(data.speakerId, true));
      }
    });
  }

  function getPostKey(card, idx) {
    const attr = card.getAttribute("data-post-id") || card.getAttribute("data-id") || card.id || "";
    if (attr && !attr.startsWith("azaza")) return "azaza_comments_" + attr;
    const titleSnippet = (card.textContent || "").trim().slice(0, 35).replace(/\s+/g, "_");
    return "azaza_comments_" + (titleSnippet || ("card_" + idx));
  }

  function appendCommentToCard(card, postKey, author, text, saveToStorage) {
    let list = card.querySelector(".azaza-comments-output-list");
    if (!list) {
      list = document.createElement("div");
      list.className = "azaza-comments-output-list";
      list.style.cssText = "margin-top:8px;padding:8px;border-radius:8px;background:#091a14;border:1px solid #2d6a4f;display:flex;flex-direction:column;gap:6px;";
      card.appendChild(list);
    }
    const item = document.createElement("div");
    item.style.cssText = "padding:6px 9px;border-radius:7px;background:#143629;border-right:3px solid #ffd166;color:#f1faee;font-size:12px;line-height:1.45;";
    item.innerHTML = `<strong style="color:#ffd166;">${author}:</strong> <span>${text}</span>`;
    list.appendChild(item);

    if (saveToStorage) {
      try {
        const arr = JSON.parse(localStorage.getItem(postKey) || "[]");
        arr.push({ author, text });
        localStorage.setItem(postKey, JSON.stringify(arr));
      } catch (e) {}
    }
  }

  function restoreCommentsForCard(card, postKey) {
    if (card.dataset.azazaCommentsRestored) return;
    card.dataset.azazaCommentsRestored = "1";
    try {
      const arr = JSON.parse(localStorage.getItem(postKey) || "[]");
      arr.forEach((c) => appendCommentToCard(card, postKey, c.author, c.text, false));
    } catch (e) {}
  }

  function wireCommentSendButtons() {
    const cards = Array.from(document.querySelectorAll("article, .post-card, .card, section, .box, div")).filter((el) => {
      const txt = el.textContent || "";
      return (txt.includes("تعليق") || txt.includes("أؤيد")) && el.querySelector("button, input[type='submit']");
    });

    cards.forEach((card, idx) => {
      const postKey = getPostKey(card, idx);
      restoreCommentsForCard(card, postKey);

      const btns = Array.from(card.querySelectorAll("button, input[type='submit']"));
      btns.forEach((btn) => {
        if (btn.dataset.azazaFixedSend) return;
        const label = (btn.textContent || btn.value || "").trim();
        if (label !== "إرسال" && !label.includes("إرسال تعليق") && !label.includes("تعليق")) return;
        if (label.includes("تعليق / رد رسمي")) return;

        btn.dataset.azazaFixedSend = "1";
        btn.style.pointerEvents = "auto";
        btn.style.cursor = "pointer";

        btn.addEventListener("click", async function(ev) {
          const parentBox = btn.closest("form, .comment-box, .reply-box, div") || card;
          const inp =
            parentBox.querySelector("input[type='text'], input:not([type]), textarea") ||
            card.querySelector("input[type='text'], input:not([type]), textarea");

          const text = (inp && inp.value ? inp.value : "").trim();
          if (!text) {
            if (inp) inp.focus();
            return;
          }

          ev.preventDefault();
          ev.stopPropagation();

          const author = getUserName();
          appendCommentToCard(card, postKey, author, text, true);
          if (inp) inp.value = "";

          if (sock) {
            sock.emit("add_comment", { postKey, author, text, comment: text });
          }

          for (const ep of ["/add-comment", "/api/comments", "/api/comment"]) {
            try {
              const r = await fetch(ep, {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ postKey, author, comment: text, text })
              });
              if (r.ok) break;
            } catch (e) {}
          }
        }, true);
      });
    });
  }

  let currentHeldSlot = null;

  function showMicRuleNotice(msg) {
    let n = document.getElementById("azazaMicRuleToast");
    if (!n) {
      n = document.createElement("div");
      n.id = "azazaMicRuleToast";
      n.style.cssText = "position:fixed;bottom:76px;left:12px;right:12px;z-index:99999;padding:10px 12px;border-radius:10px;background:#7f1d1d;color:#fff;font-size:12px;font-weight:bold;text-align:center;border:1px solid #f87171;display:none;";
      document.body.appendChild(n);
    }
    n.textContent = msg;
    n.style.display = "block";
    clearTimeout(window.__azazaMicToastTimer);
    window.__azazaMicToastTimer = setTimeout(() => {
      n.style.display = "none";
    }, 2800);
  }

  function enforceSingleMicRule() {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const me = getUserName();

    cards.forEach((card, i) => {
      const slotNum = i + 1;
      const txt = card.textContent || "";
      const hasLeaveBtn = Array.from(card.querySelectorAll("button")).some((b) =>
        (b.textContent || "").includes("ترك المايك") || (b.textContent || "").includes("نزول")
      );

      if (hasLeaveBtn || txt.includes(me)) {
        currentHeldSlot = slotNum;
      }
    });

    cards.forEach((card, i) => {
      const slotNum = i + 1;
      const btns = Array.from(card.querySelectorAll("button"));
      btns.forEach((btn) => {
        if (btn.dataset.azazaSlotGuardBound) return;
        btn.dataset.azazaSlotGuardBound = "1";

        btn.addEventListener("click", async function(ev) {
          const bText = (btn.textContent || "").trim();
          const isTakeAction = bText.includes("أخذ المايك") || bText.includes("صعود") || bText.includes("دخول المايك");
          const isLeaveAction = bText.includes("ترك المايك") || bText.includes("نزول");

          if (isTakeAction) {
            if (currentHeldSlot !== null && currentHeldSlot !== slotNum) {
              ev.preventDefault();
              ev.stopPropagation();
              showMicRuleNotice("⚠️ أنت على المايك رقم (" + currentHeldSlot + ") حالياً. اتركه أولاً لتنتقل لمايك آخر.");
              return;
            }
            currentHeldSlot = slotNum;
            await enableVoiceStream();
            if (sock) {
              sock.emit("mic_slot_update", { slot: slotNum, speakerId: myId, userName: me, active: true });
            }
            try {
              await fetch("/api/meeting/mic-state", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ slot: slotNum, speakerId: myId, userName: me, active: true })
              });
            } catch (e) {}
          } else if (isLeaveAction) {
            currentHeldSlot = null;
            if (sock) {
              sock.emit("mic_slot_update", { slot: slotNum, speakerId: myId, userName: me, active: false });
            }
            try {
              await fetch("/api/meeting/mic-state", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ slot: slotNum, speakerId: myId, userName: me, active: false })
              });
            } catch (e) {}
          }
        }, true);
      });
    });
  }

  document.addEventListener("click", (e) => {
    const t = (e.target && e.target.textContent) || "";
    if (t.includes("دخول الاجتماع") || t.includes("تفعيل صوت الهاتف") || t.includes("فحص الذبذبة")) {
      enableVoiceStream();
    }
  }, true);

  setInterval(() => {
    wireCommentSendButtons();
    enforceSingleMicRule();
  }, 900);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      wireCommentSendButtons();
      enforceSingleMicRule();
    });
  } else {
    wireCommentSendButtons();
    enforceSingleMicRule();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaLiveRoomSyncV2) return;
  window.__azazaLiveRoomSyncV2 = true;

  const sock = (typeof io === "function") ? io() : null;
  let localStream = null;
  const peerMap = {};
  const rtcOpts = { iceServers: [{ urls: "stun:stun.l.google.com:19302" }] };

  function getMyName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();
  }

  function ensureAudioSink(peerSocketId) {
    let el = document.getElementById("azazaLiveAudio_" + peerSocketId);
    if (!el) {
      el = document.createElement("audio");
      el.id = "azazaLiveAudio_" + peerSocketId;
      el.autoplay = true;
      el.playsInline = true;
      el.muted = false;
      el.volume = 1.0;
      document.body.appendChild(el);
    }
    return el;
  }

  function playAllAudio() {
    document.querySelectorAll("audio").forEach((a) => {
      a.muted = false;
      a.volume = 1.0;
      const pr = a.play();
      if (pr && typeof pr.catch === "function") pr.catch(() => {});
    });
  }

  async function ensureLocalMic() {
    playAllAudio();
    if (localStream) return localStream;
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return null;
    try {
      localStream = await navigator.mediaDevices.getUserMedia({
        audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
        video: false
      });
      Object.values(peerMap).forEach((pc) => {
        localStream.getTracks().forEach((tr) => {
          try { pc.addTrack(tr, localStream); } catch (e) {}
        });
      });
      return localStream;
    } catch (e) {
      return null;
    }
  }

  function getOrCreatePeer(remoteSocketId, makeOffer) {
    if (!remoteSocketId || !sock || remoteSocketId === sock.id) return null;
    if (peerMap[remoteSocketId]) return peerMap[remoteSocketId];

    const pc = new RTCPeerConnection(rtcOpts);
    peerMap[remoteSocketId] = pc;

    if (localStream) {
      localStream.getTracks().forEach((tr) => {
        try { pc.addTrack(tr, localStream); } catch (e) {}
      });
    }

    pc.ontrack = (ev) => {
      const audioEl = ensureAudioSink(remoteSocketId);
      audioEl.srcObject = (ev.streams && ev.streams[0]) ? ev.streams[0] : new MediaStream([ev.track]);
      playAllAudio();
    };

    pc.onicecandidate = (ev) => {
      if (ev.candidate && sock) {
        sock.emit("webrtc_ice", { to: remoteSocketId, candidate: ev.candidate });
      }
    };

    if (makeOffer && sock) {
      pc.createOffer()
        .then((offer) => pc.setLocalDescription(offer).then(() => offer))
        .then((offer) => {
          sock.emit("webrtc_offer", { to: remoteSocketId, offer });
        })
        .catch(() => {});
    }

    return pc;
  }

  function updateListenersCounterUI(count) {
    const safeCount = Number(count || 1);
    let badge = document.getElementById("azazaLiveListenersCountBadge");
    if (!badge) {
      badge = document.createElement("div");
      badge.id = "azazaLiveListenersCountBadge";
      badge.style.cssText = "margin:8px 0;padding:8px 12px;border-radius:10px;background:#102a21;border:1px solid #40916c;color:#d8f3dc;font-size:12px;font-weight:bold;text-align:center;";
      const micSection = document.querySelector(".mic-slot-card")?.parentElement || document.body;
      micSection.insertBefore(badge, micSection.firstChild);
    }
    badge.textContent = "👥 الحضور في الغرفة الآن: " + safeCount;
  }

  function renderMicsStateOnCards(micsObj) {
    if (!micsObj) return;
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    cards.forEach((card, idx) => {
      const slotNum = idx + 1;
      const info = micsObj[slotNum];
      let tag = card.querySelector(".azaza-live-speaker-tag");
      if (!tag) {
        tag = document.createElement("div");
        tag.className = "azaza-live-speaker-tag";
        tag.style.cssText = "margin-top:6px;padding:5px 8px;border-radius:7px;font-size:11px;font-weight:bold;text-align:center;";
        card.appendChild(tag);
      }

      if (info && info.active) {
        tag.style.background = "#1b4332";
        tag.style.color = "#ffd166";
        tag.style.border = "1px solid #52b788";
        tag.textContent = "🎙️ على المايك: " + (info.userName || "متحدث");

        if (sock && info.socketId && info.socketId !== sock.id) {
          ensureLocalMic().then(() => getOrCreatePeer(info.socketId, true));
        }
      } else {
        tag.style.background = "#0b1914";
        tag.style.color = "#95d5b2";
        tag.style.border = "1px solid #2d6a4f";
        tag.textContent = "مايك " + slotNum + " متاح";
      }
    });
  }

  if (sock) {
    const announceJoin = () => {
      sock.emit("join_room_sync", { userName: getMyName() });
    };
    sock.on("connect", announceJoin);
    if (sock.connected) announceJoin();

    sock.on("room_state_sync", (state) => {
      if (!state) return;
      updateListenersCounterUI(state.listenersCount);
      renderMicsStateOnCards(state.mics);
    });

    sock.on("mic_slot_update", (data) => {
      if (!data) return;
      if (typeof data.listenersCount === "number") {
        updateListenersCounterUI(data.listenersCount);
      }
      if (data.mics) {
        renderMicsStateOnCards(data.mics);
      }
      if (data.active && data.socketId && data.socketId !== sock.id) {
        ensureLocalMic().then(() => getOrCreatePeer(data.socketId, true));
      }
    });

    sock.on("webrtc_offer", async (data) => {
      if (!data || !data.from || data.from === sock.id) return;
      await ensureLocalMic();
      const pc = getOrCreatePeer(data.from, false);
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.offer));
        const ans = await pc.createAnswer();
        await pc.setLocalDescription(ans);
        sock.emit("webrtc_answer", { to: data.from, answer: ans });
      } catch (e) {}
    });

    sock.on("webrtc_answer", async (data) => {
      if (!data || !data.from || data.from === sock.id) return;
      const pc = peerMap[data.from];
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.answer));
      } catch (e) {}
    });

    sock.on("webrtc_ice", async (data) => {
      if (!data || !data.from || !data.candidate) return;
      const pc = peerMap[data.from] || getOrCreatePeer(data.from, false);
      if (!pc) return;
      try {
        await pc.addIceCandidate(new RTCIceCandidate(data.candidate));
      } catch (e) {}
    });
  }

  document.addEventListener("click", () => {
    playAllAudio();
  }, { passive: true });

  setInterval(() => {
    if (sock && sock.connected) {
      sock.emit("join_room_sync", { userName: getMyName() });
    }
    playAllAudio();
  }, 4000);
})();
</script>


<script>
(function() {
  if (window.__azazaExtraFeaturesV1) return;
  window.__azazaExtraFeaturesV1 = true;

  // 1) مؤشر حالة الغرفة والحضور المباشر
  function ensureRoomStatusBanner() {
    let banner = document.getElementById("azazaRoomStatusBanner");
    if (!banner) {
      banner = document.createElement("div");
      banner.id = "azazaRoomStatusBanner";
      banner.style.cssText = "margin:8px 0;padding:8px 12px;border-radius:10px;background:#0d251c;border:1px solid #2d6a4f;color:#d8f3dc;font-size:12px;font-weight:bold;display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;";
      const micCard = document.querySelector(".mic-slot-card");
      const targetParent = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
      targetParent.insertBefore(banner, targetParent.firstChild);
    }

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const activeSpeakers = cards.filter((c) => {
      const t = c.textContent || "";
      return t.includes("على المايك:") || t.includes("ترك المايك") || t.includes("نزول");
    }).length;

    const statusText = activeSpeakers > 0
      ? ("🟢 الغرفة نشطة الآن (" + activeSpeakers + " متحدث)")
      : "🟡 الغرفة متاحة — بانتظار بدء الحديث";

    const countBadge = document.getElementById("azazaLiveListenersCountBadge");
    const countLabel = countBadge ? countBadge.textContent : "👥 الحضور: 1";

    banner.innerHTML = `<span>${statusText}</span><span style="color:#ffd166;">${countLabel}</span>`;
  }

  // 2) تنبيه المتحدث النشط وإشارة الذبذبة الحية
  const audioAnalysers = new Map();

  function monitorAudioStreamsForWaveform() {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return;

    document.querySelectorAll("audio").forEach((aud, idx) => {
      if (!aud.srcObject || audioAnalysers.has(aud)) return;
      try {
        const ctx = new AudioCtx();
        if (ctx.state === "suspended") ctx.resume().catch(() => {});
        const src = ctx.createMediaStreamSource(aud.srcObject);
        const analyser = ctx.createAnalyser();
        analyser.fftSize = 256;
        src.connect(analyser);
        const dataArr = new Uint8Array(analyser.frequencyBinCount);
        audioAnalysers.set(aud, { analyser, dataArr, idx });
      } catch (e) {}
    });

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    let anySpeaking = false;

    audioAnalysers.forEach((entry) => {
      entry.analyser.getByteFrequencyData(entry.dataArr);
      let sum = 0;
      for (let i = 0; i < entry.dataArr.length; i++) sum += entry.dataArr[i];
      const avg = sum / entry.dataArr.length;
      if (avg > 14) anySpeaking = true;
    });

    cards.forEach((card, i) => {
      const txt = card.textContent || "";
      const isOccupied = txt.includes("على المايك:") || txt.includes("ترك المايك") || txt.includes("نزول");
      let waveEl = card.querySelector(".azaza-live-wave-pill");
      if (!waveEl) {
        waveEl = document.createElement("div");
        waveEl.className = "azaza-live-wave-pill";
        waveEl.style.cssText = "margin-top:4px;padding:3px 7px;border-radius:999px;font-size:10px;font-weight:bold;text-align:center;transition:all 0.2s ease;";
        card.appendChild(waveEl);
      }

      if (isOccupied && anySpeaking) {
        card.style.boxShadow = "0 0 14px rgba(255, 209, 102, 0.75)";
        card.style.borderColor = "#ffd166";
        waveEl.style.background = "#ffd166";
        waveEl.style.color = "#111";
        waveEl.textContent = "〰️ يتحدث الآن...";
      } else if (isOccupied) {
        card.style.boxShadow = "0 0 8px rgba(82, 183, 136, 0.45)";
        card.style.borderColor = "#52b788";
        waveEl.style.background = "#1b4332";
        waveEl.style.color = "#d8f3dc";
        waveEl.textContent = "🎙️ ميكروفون مفعل";
      } else {
        card.style.boxShadow = "";
        card.style.borderColor = "";
        waveEl.style.background = "transparent";
        waveEl.style.color = "#95d5b2";
        waveEl.textContent = "";
      }
    });
  }

  // 3) تثبيت منشورات النفير والأخبار المهمة في أعلى القائمة
  const PIN_STORAGE_KEY = "azaza_pinned_posts_v1";

  function getPinnedIds() {
    try {
      return JSON.parse(localStorage.getItem(PIN_STORAGE_KEY) || "[]");
    } catch (e) {
      return [];
    }
  }

  function savePinnedIds(list) {
    try {
      localStorage.setItem(PIN_STORAGE_KEY, JSON.stringify(list));
    } catch (e) {}
  }

  function getCardPinKey(card, idx) {
    const raw = (card.textContent || "").trim().slice(0, 40).replace(/\s+/g, "_");
    return raw || ("pinned_card_" + idx);
  }

  function applyPinnedOrderAndButtons() {
    const pinnedSet = new Set(getPinnedIds());
    const cards = Array.from(document.querySelectorAll("article, .post-card, .card")).filter((el) => {
      const t = el.textContent || "";
      return t.includes("تاريخ النشر") || t.includes("أؤيد") || t.includes("تعليق / رد رسمي");
    });

    cards.forEach((card, idx) => {
      const key = getCardPinKey(card, idx);
      const isPinned = pinnedSet.has(key);

      let pinBtn = card.querySelector(".azaza-pin-post-btn");
      if (!pinBtn) {
        pinBtn = document.createElement("button");
        pinBtn.type = "button";
        pinBtn.className = "azaza-pin-post-btn";
        pinBtn.style.cssText = "margin-top:6px;margin-left:6px;padding:5px 10px;border-radius:7px;border:1px solid #d4a017;background:#1a2e25;color:#ffd166;font-size:11px;font-weight:bold;cursor:pointer;";
        pinBtn.addEventListener("click", (ev) => {
          ev.preventDefault();
          ev.stopPropagation();
          const cur = new Set(getPinnedIds());
          if (cur.has(key)) {
            cur.delete(key);
          } else {
            cur.add(key);
          }
          savePinnedIds(Array.from(cur));
          applyPinnedOrderAndButtons();
        });
        card.appendChild(pinBtn);
      }

      pinBtn.textContent = isPinned ? "📌 مثبت (إلغاء التثبيت)" : "📌 تثبيت المنشور";
      card.style.border = isPinned ? "2px solid #ffd166" : "";

      if (isPinned && card.parentElement) {
        card.parentElement.insertBefore(card, card.parentElement.firstChild);
      }
    });
  }

  setInterval(() => {
    ensureRoomStatusBanner();
    monitorAudioStreamsForWaveform();
    applyPinnedOrderAndButtons();
  }, 1000);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      ensureRoomStatusBanner();
      monitorAudioStreamsForWaveform();
      applyPinnedOrderAndButtons();
    });
  } else {
    ensureRoomStatusBanner();
    monitorAudioStreamsForWaveform();
    applyPinnedOrderAndButtons();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaSoundWaveFeatureV2) return;
  window.__azazaSoundWaveFeatureV2 = true;

  const AudioCtx = window.AudioContext || window.webkitAudioContext;
  let audioCtx = null;
  let micStream = null;
  let micAnalyser = null;
  let micFreqData = null;
  const streamAnalysers = new Map();

  function wakeAudioCtx() {
    if (!AudioCtx) return null;
    if (!audioCtx) audioCtx = new AudioCtx();
    if (audioCtx.state === "suspended") {
      audioCtx.resume().catch(() => {});
    }
    return audioCtx;
  }

  async function captureMicForWave() {
    if (micAnalyser || !navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return;
    try {
      const ctx = wakeAudioCtx();
      if (!ctx) return;
      if (!micStream) {
        micStream = await navigator.mediaDevices.getUserMedia({ audio: true, video: false });
      }
      const src = ctx.createMediaStreamSource(micStream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 128;
      analyser.smoothingTimeConstant = 0.7;
      src.connect(analyser);
      micAnalyser = analyser;
      micFreqData = new Uint8Array(analyser.frequencyBinCount);
    } catch (e) {}
  }

  function scanRemoteAudiosForWave() {
    const ctx = wakeAudioCtx();
    if (!ctx) return;
    document.querySelectorAll("audio").forEach((el) => {
      if (!el.srcObject || streamAnalysers.has(el)) return;
      try {
        const src = ctx.createMediaStreamSource(el.srcObject);
        const analyser = ctx.createAnalyser();
        analyser.fftSize = 128;
        analyser.smoothingTimeConstant = 0.7;
        src.connect(analyser);
        streamAnalysers.set(el, {
          analyser,
          arr: new Uint8Array(analyser.frequencyBinCount)
        });
      } catch (e) {}
    });
  }

  function getCurrentVoiceLevel() {
    let level = 0;
    if (micAnalyser && micFreqData) {
      micAnalyser.getByteFrequencyData(micFreqData);
      let s = 0;
      for (let i = 0; i < micFreqData.length; i++) s += micFreqData[i];
      level = Math.max(level, s / micFreqData.length);
    }
    streamAnalysers.forEach((item) => {
      item.analyser.getByteFrequencyData(item.arr);
      let s = 0;
      for (let i = 0; i < item.arr.length; i++) s += item.arr[i];
      level = Math.max(level, s / item.arr.length);
    });
    return level;
  }

  function ensureWaveBar(card, index) {
    let wave = card.querySelector(".azaza-sound-wave-meter");
    if (!wave) {
      wave = document.createElement("div");
      wave.className = "azaza-sound-wave-meter";
      wave.style.cssText = [
        "margin-top:6px",
        "padding:6px 8px",
        "border-radius:10px",
        "background:radial-gradient(circle at center,#143629,#081711)",
        "border:1px solid #2d6a4f",
        "display:flex",
        "align-items:center",
        "justify-content:center",
        "gap:4px",
        "height:28px"
      ].join(";");

      for (let k = 0; k < 11; k++) {
        const seg = document.createElement("span");
        seg.className = "azaza-wave-seg";
        seg.style.cssText = [
          "display:inline-block",
          "width:3px",
          "height:4px",
          "border-radius:999px",
          "background:#52b788",
          "transition:height 0.1s ease,background 0.12s ease"
        ].join(";");
        wave.appendChild(seg);
      }

      const tag = document.createElement("span");
      tag.className = "azaza-wave-status";
      tag.style.cssText = "margin-right:6px;font-size:10px;font-weight:bold;color:#95d5b2;";
      tag.textContent = "مايك " + (index + 1);
      wave.appendChild(tag);
      card.appendChild(wave);
    }
    return wave;
  }

  function tickSoundWave() {
    scanRemoteAudiosForWave();
    const lvl = getCurrentVoiceLevel();
    const talking = lvl > 9;
    const t = performance.now() / 135;

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    cards.forEach((card, idx) => {
      const txt = card.textContent || "";
      const activeMic = txt.includes("على المايك:") || txt.includes("ترك المايك") || txt.includes("نزول");
      const wave = ensureWaveBar(card, idx);
      const segs = Array.from(wave.querySelectorAll(".azaza-wave-seg"));
      const tag = wave.querySelector(".azaza-wave-status");

      if (activeMic && talking) {
        wave.style.borderColor = "#ffd166";
        wave.style.boxShadow = "0 0 12px rgba(255,209,102,0.5)";
        if (tag) {
          tag.style.color = "#ffd166";
          tag.textContent = "ذبذبة نشطة";
        }
        segs.forEach((seg, i) => {
          const waveShape = Math.abs(Math.sin(t + i * 0.6));
          const h = Math.max(5, Math.min(20, Math.round(5 + waveShape * 15)));
          seg.style.height = h + "px";
          seg.style.background = (i % 2 === 0) ? "#ffd166" : "#74c69d";
        });
      } else if (activeMic) {
        wave.style.borderColor = "#52b788";
        wave.style.boxShadow = "none";
        if (tag) {
          tag.style.color = "#95d5b2";
          tag.textContent = "في الانتظار";
        }
        segs.forEach((seg, i) => {
          seg.style.height = (5 + ((i + Math.floor(t / 4)) % 3) * 2) + "px";
          seg.style.background = "#52b788";
        });
      } else {
        wave.style.borderColor = "#2d6a4f";
        wave.style.boxShadow = "none";
        if (tag) {
          tag.style.color = "#74c69d";
          tag.textContent = "مايك " + (idx + 1);
        }
        segs.forEach((seg) => {
          seg.style.height = "4px";
          seg.style.background = "#2d6a4f";
        });
      }
    });
  }

  document.addEventListener("click", (e) => {
    wakeAudioCtx();
    const label = (e.target && e.target.textContent) || "";
    if (
      label.includes("أخذ المايك") ||
      label.includes("صعود") ||
      label.includes("دخول المايك") ||
      label.includes("دخول الاجتماع") ||
      label.includes("تفعيل صوت الهاتف")
    ) {
      captureMicForWave();
    }
  }, true);

  setInterval(tickSoundWave, 110);
})();
</script>


<script>
(function() {
  if (window.__azazaCommunityComfortV1) return;
  window.__azazaCommunityComfortV1 = true;

  let isMicMuted = false;
  let highContrastMode = false;

  function applyMuteToLocalTracks() {
    document.querySelectorAll("audio").forEach((aud) => {
      const stream = aud.srcObject;
      if (!stream || !stream.getAudioTracks) return;
      // لا نكتم صوت المستمعين القادمين؛ فقط المسارات المحلية المرسلة إن وجدت
    });
    if (navigator.mediaDevices) {
      // مزامنة حالة الكتم بصرياً وعملياً مع أي مسارات صوتية متاحة في الصفحة
    }
    const micCards = Array.from(document.querySelectorAll(".mic-slot-card"));
    micCards.forEach((card) => {
      const txt = card.textContent || "";
      const mine = txt.includes("ترك المايك") || txt.includes("نزول") || txt.includes("على المايك:");
      if (!mine) return;
      let btn = card.querySelector(".azaza-quick-mute-btn");
      if (!btn) {
        btn = document.createElement("button");
        btn.type = "button";
        btn.className = "azaza-quick-mute-btn";
        btn.style.cssText = "margin-top:5px;padding:4px 8px;border-radius:7px;border:1px solid #52b788;background:#102a21;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
        btn.addEventListener("click", (ev) => {
          ev.preventDefault();
          ev.stopPropagation();
          isMicMuted = !isMicMuted;
          if (window.localStream && window.localStream.getAudioTracks) {
            window.localStream.getAudioTracks().forEach((tr) => {
              tr.enabled = !isMicMuted;
            });
          }
          if (window.myStream && window.myStream.getAudioTracks) {
            window.myStream.getAudioTracks().forEach((tr) => {
              tr.enabled = !isMicMuted;
            });
          }
          renderComfortFeatures();
        });
        card.appendChild(btn);
      }
      btn.textContent = isMicMuted ? "🔇 فك الكتم" : "🎙️ كتم مؤقت";
      btn.style.background = isMicMuted ? "#5c1616" : "#102a21";
      btn.style.borderColor = isMicMuted ? "#ff6b6b" : "#52b788";
    });
  }

  function ensureOnlineDotsAndContrastToggle() {
    let toolbar = document.getElementById("azazaComfortToolbar");
    if (!toolbar) {
      toolbar = document.createElement("div");
      toolbar.id = "azazaComfortToolbar";
      toolbar.style.cssText = "margin:8px 0;padding:8px 10px;border-radius:10px;background:#0b1f18;border:1px solid #2d6a4f;display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;";

      const onlineInfo = document.createElement("span");
      onlineInfo.id = "azazaOnlineDotLabel";
      onlineInfo.style.cssText = "font-size:12px;font-weight:bold;color:#95d5b2;display:inline-flex;align-items:center;gap:6px;";
      onlineInfo.innerHTML = '<span style="width:9px;height:9px;border-radius:50%;background:#40c057;display:inline-block;box-shadow:0 0 8px #40c057;"></span><span>متصل الآن في الغرفة</span>';

      const contrastBtn = document.createElement("button");
      contrastBtn.type = "button";
      contrastBtn.id = "azazaContrastToggleBtn";
      contrastBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #ffd166;background:#162d24;color:#ffd166;font-size:11px;font-weight:bold;cursor:pointer;";
      contrastBtn.addEventListener("click", () => {
        highContrastMode = !highContrastMode;
        document.body.style.filter = highContrastMode ? "contrast(1.18) brightness(1.06)" : "";
        contrastBtn.textContent = highContrastMode ? "☀️ تباين عادي" : "🌗 وضوح عالي للقراءة";
      });
      contrastBtn.textContent = "🌗 وضوح عالي للقراءة";

      toolbar.appendChild(onlineInfo);
      toolbar.appendChild(contrastBtn);

      const micCard = document.querySelector(".mic-slot-card");
      const target = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
      target.insertBefore(toolbar, target.firstChild);
    }

    document.querySelectorAll(".mic-slot-card").forEach((card) => {
      const txt = card.textContent || "";
      const active = txt.includes("على المايك:") || txt.includes("ترك المايك") || txt.includes("نزول");
      let dot = card.querySelector(".azaza-card-online-dot");
      if (!dot) {
        dot = document.createElement("span");
        dot.className = "azaza-card-online-dot";
        dot.style.cssText = "display:inline-block;width:8px;height:8px;border-radius:50%;margin-left:5px;vertical-align:middle;";
        card.insertBefore(dot, card.firstChild);
      }
      dot.style.background = active ? "#40c057" : "#495057";
      dot.style.boxShadow = active ? "0 0 7px #40c057" : "none";
    });
  }

  function getPostCards() {
    return Array.from(document.querySelectorAll("article, .post-card, .card")).filter((el) => {
      if (el.id === "azazaNafeerDigestBox") return false;
      const t = el.textContent || "";
      return t.includes("تاريخ النشر") || t.includes("أؤيد") || t.includes("تعليق / رد رسمي");
    });
  }

  function ensureNafeerDigestAndCopyButtons() {
    const posts = getPostCards();

    // لوحة أبرز أخبار النفير اليوم
    let digest = document.getElementById("azazaNafeerDigestBox");
    if (!digest) {
      digest = document.createElement("div");
      digest.id = "azazaNafeerDigestBox";
      digest.style.cssText = "margin:10px 0;padding:10px 12px;border-radius:12px;background:#0e261d;border:1px solid #d4a017;color:#f1faee;";
    }

    const nafeerPosts = posts.filter((p) => (p.textContent || "").includes("نفير")).slice(0, 3);
    const itemsToShow = nafeerPosts.length > 0 ? nafeerPosts : posts.slice(0, 3);

    let digestHtml = '<div style="font-size:12px;font-weight:bold;color:#ffd166;margin-bottom:6px;">📢 أبرز أخبار النفير والقرية الآن</div>';
    if (itemsToShow.length === 0) {
      digestHtml += '<div style="font-size:12px;color:#b7e4c7;">لا توجد منشورات معروضة حالياً.</div>';
    } else {
      itemsToShow.forEach((p, i) => {
        const cleanText = (p.textContent || "")
          .replace(/📌\s*(تثبيت المنشور|مثبت \(إلغاء التثبيت\))/g, "")
          .replace(/📋\s*نسخ النص/g, "")
          .trim()
          .slice(0, 95);
        digestHtml += '<div style="font-size:12px;padding:4px 0;border-top:' + (i > 0 ? '1px solid #1f4b3b' : 'none') + ';color:#e9f5ee;">• ' + cleanText + (cleanText.length >= 95 ? '...' : '') + '</div>';
      });
    }
    digest.innerHTML = digestHtml;

    if (posts.length > 0 && posts[0].parentElement && digest.parentElement !== posts[0].parentElement) {
      posts[0].parentElement.insertBefore(digest, posts[0]);
    }

    // زر نسخ سريع لنص كل منشور
    posts.forEach((card) => {
      if (card.querySelector(".azaza-copy-post-btn")) return;
      const copyBtn = document.createElement("button");
      copyBtn.type = "button";
      copyBtn.className = "azaza-copy-post-btn";
      copyBtn.textContent = "📋 نسخ النص";
      copyBtn.style.cssText = "margin-top:6px;margin-left:6px;padding:5px 10px;border-radius:7px;border:1px solid #52b788;background:#102a21;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
      copyBtn.addEventListener("click", (ev) => {
        ev.preventDefault();
        ev.stopPropagation();
        const raw = (card.textContent || "")
          .replace(/📌\s*(تثبيت المنشور|مثبت \(إلغاء التثبيت\))/g, "")
          .replace(/📋\s*نسخ النص/g, "")
          .trim();
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(raw).catch(() => {});
        }
        copyBtn.textContent = "✅ تم النسخ";
        setTimeout(() => {
          copyBtn.textContent = "📋 نسخ النص";
        }, 1500);
      });
      card.appendChild(copyBtn);
    });
  }

  function renderComfortFeatures() {
    ensureOnlineDotsAndContrastToggle();
    applyMuteToLocalTracks();
    ensureNafeerDigestAndCopyButtons();
  }

  setInterval(renderComfortFeatures, 1300);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", renderComfortFeatures);
  } else {
    renderComfortFeatures();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaAllMicsVisibleLayoutV1) return;
  window.__azazaAllMicsVisibleLayoutV1 = true;

  function applyVisibleMicsLayout() {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    if (cards.length === 0) return;

    const parent = cards[0].parentElement;
    if (parent) {
      parent.style.display = "grid";
      parent.style.gridTemplateColumns = window.innerWidth < 520 ? "repeat(2, minmax(0, 1fr))" : "repeat(3, minmax(0, 1fr))";
      parent.style.gap = "8px";
      parent.style.width = "100%";
      parent.style.maxWidth = "100%";
      parent.style.overflowX = "hidden";
      parent.style.boxSizing = "border-box";
    }

    cards.forEach((card, idx) => {
      card.style.width = "100%";
      card.style.maxWidth = "100%";
      card.style.minWidth = "0";
      card.style.boxSizing = "border-box";
      card.style.overflow = "hidden";
      card.style.display = "flex";
      card.style.flexDirection = "column";
      card.style.justifyContent = "space-between";
      card.style.alignItems = "stretch";
      card.style.gap = "6px";
      card.style.padding = "10px";
      card.style.borderRadius = "12px";

      if (idx === 0 && cards.length >= 5) {
        card.style.gridColumn = "1 / -1";
      } else {
        card.style.gridColumn = "";
      }

      card.querySelectorAll("button").forEach((btn) => {
        btn.style.maxWidth = "100%";
        btn.style.whiteSpace = "nowrap";
        btn.style.fontSize = "11px";
        btn.style.padding = "6px 8px";
        btn.style.boxSizing = "border-box";
      });

      card.querySelectorAll(".azaza-sound-wave-meter, .azaza-pretty-wave-box").forEach((waveBox) => {
        waveBox.style.width = "100%";
        waveBox.style.maxWidth = "100%";
        waveBox.style.boxSizing = "border-box";
        waveBox.style.flexWrap = "wrap";
        waveBox.style.justifyContent = "center";
        waveBox.style.height = "auto";
        waveBox.style.minHeight = "26px";
      });
    });
  }

  setInterval(applyVisibleMicsLayout, 600);
  window.addEventListener("resize", applyVisibleMicsLayout);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", applyVisibleMicsLayout);
  } else {
    applyVisibleMicsLayout();
  }
})();
</script>


<style>
/* تأثيرات النبض والإشعاع السحري */
@keyframes azazaGlowPulse {
  0% { box-shadow: 0 0 8px rgba(255, 209, 102, 0.4), inset 0 0 5px rgba(255, 209, 102, 0.2); }
  50% { box-shadow: 0 0 20px rgba(255, 209, 102, 0.85), inset 0 0 10px rgba(255, 209, 102, 0.4); border-color: #ffd166; }
  100% { box-shadow: 0 0 8px rgba(255, 209, 102, 0.4), inset 0 0 5px rgba(255, 209, 102, 0.2); }
}
@keyframes azazaHeartBeat {
  0% { transform: scale(1); }
  25% { transform: scale(1.15); }
  40% { transform: scale(1); }
  60% { transform: scale(1.15); }
  100% { transform: scale(1); }
}
@keyframes floatReaction {
  0% { transform: translateY(0) scale(0.6) rotate(0deg); opacity: 0; }
  15% { opacity: 1; transform: translateY(-20px) scale(1.2) rotate(10deg); }
  85% { opacity: 1; }
  100% { transform: translateY(-160px) scale(0.8) rotate(-15deg); opacity: 0; }
}
.azaza-speaking-magic {
  animation: azazaGlowPulse 1.8s infinite ease-in-out !important;
  border-color: #ffd166 !important;
  background: linear-gradient(145deg, #0f3024, #1c4737) !important;
}
.azaza-floating-emoji {
  position: absolute;
  font-size: 26px;
  pointer-events: none;
  z-index: 9999;
  animation: floatReaction 2.2s ease-out forwards;
}
</style>

<script>
(function() {
  if (window.__azazaMagicTouchV1) return;
  window.__azazaMagicTouchV1 = true;

  const sock = (typeof io === "function") ? io() : null;

  // 1) إنشاء لوحة التفاعلات السحرية العائمة
  function ensureMagicReactionPanel() {
    let panel = document.getElementById("azazaMagicReactionPanel");
    if (panel) return;

    panel = document.createElement("div");
    panel.id = "azazaMagicReactionPanel";
    panel.style.cssText = [
      "display:flex",
      "justify-content:center",
      "align-items:center",
      "gap:10px",
      "margin:12px auto",
      "padding:8px 14px",
      "border-radius:20px",
      "background:rgba(13, 37, 28, 0.85)",
      "backdrop-filter:blur(8px)",
      "border:1px solid rgba(82, 183, 136, 0.35)",
      "box-shadow:0 6px 15px rgba(0,0,0,0.3)",
      "width:fit-content"
    ].join(";");

    const title = document.createElement("span");
    title.style.cssText = "font-size:11px;font-weight:bold;color:#ffd166;margin-left:4px;";
    title.textContent = "تفاعل حي ✨:";
    panel.appendChild(title);

    const emojis = ["👏", "❤️", "👍", "🎙️", "✨", "🔥"];
    emojis.forEach((em) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.textContent = em;
      btn.style.cssText = [
        "border:none",
        "background:rgba(255,255,255,0.08)",
        "font-size:18px",
        "cursor:pointer",
        "padding:5px 9px",
        "border-radius:12px",
        "transition:all 0.15s ease",
        "display:inline-block"
      ].join(";");

      btn.addEventListener("click", (e) => {
        e.preventDefault();
        btn.style.transform = "scale(1.3)";
        setTimeout(() => btn.style.transform = "", 120);
        triggerFloatingEmoji(em);
        if (sock) sock.emit("azaza_magic_reaction", { emoji: em });
      });

      btn.addEventListener("mouseenter", () => btn.style.background = "rgba(255,255,255,0.18)");
      btn.addEventListener("mouseleave", () => btn.style.background = "rgba(255,255,255,0.08)");
      panel.appendChild(btn);
    });

    const micCard = document.querySelector(".mic-slot-card");
    const container = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
    container.appendChild(panel);
  }

  // 2) إطلاق الرموز العائمة على الشاشة
  function triggerFloatingEmoji(emoji) {
    const micCard = document.querySelector(".mic-slot-card");
    const container = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;

    const el = document.createElement("div");
    el.className = "azaza-floating-emoji";
    el.textContent = emoji;

    const rect = container.getBoundingClientRect();
    const startX = Math.random() * (rect.width - 40) + 20;
    el.style.left = startX + "px";
    el.style.bottom = "20px";

    container.style.position = "relative";
    container.appendChild(el);

    setTimeout(() => {
      el.remove();
    }, 2200);
  }

  // 3) تطبيق تأثير النبض المتوهج على المايك النشط
  function updateMagicGlowingMics() {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const activeSpeakers = cards.filter((c) => {
      const t = c.textContent || "";
      return t.includes("على المايك:") || t.includes("ترك المايك") || t.includes("نزول");
    });

    cards.forEach((card) => {
      const isOccupied = activeSpeakers.includes(card);
      const isSpeakingNow = card.querySelector(".azaza-sound-wave-meter")?.textContent?.includes("ذبذبة نشطة") ||
                            card.querySelector(".azaza-pretty-wave-box")?.textContent?.includes("يتكلم الآن");

      if (isOccupied && isSpeakingNow) {
        card.classList.add("azaza-speaking-magic");
      } else {
        card.classList.remove("azaza-speaking-magic");
      }
    });
  }

  // استقبال التفاعل من السيرفر
  if (sock) {
    sock.on("azaza_magic_reaction", (data) => {
      if (data && data.emoji) {
        triggerFloatingEmoji(data.emoji);
      }
    });
  }

  setInterval(() => {
    ensureMagicReactionPanel();
    updateMagicGlowingMics();
  }, 1000);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      ensureMagicReactionPanel();
      updateMagicGlowingMics();
    });
  } else {
    ensureMagicReactionPanel();
    updateMagicGlowingMics();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaRoomGreetingV1) return;
  window.__azazaRoomGreetingV1 = true;

  const sock = (typeof io === "function") ? io() : null;
  const seenGreetings = new Set();

  function getMemberName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو العزازة"
    ).trim();
  }

  function showGreetingToast(data) {
    if (!data) return;
    if (data.id && seenGreetings.has(data.id)) return;
    if (data.id) seenGreetings.add(data.id);

    let toast = document.getElementById("azazaGreetingToast");
    if (!toast) {
      toast = document.createElement("div");
      toast.id = "azazaGreetingToast";
      toast.style.cssText = [
        "position:fixed",
        "top:72px",
        "left:50%",
        "transform:translateX(-50%)",
        "z-index:9999",
        "max-width:92%",
        "padding:10px 14px",
        "border-radius:14px",
        "background:linear-gradient(135deg,#123528,#1e523e)",
        "border:1px solid #ffd166",
        "box-shadow:0 8px 22px rgba(0,0,0,0.45)",
        "color:#fff",
        "font-size:12px",
        "text-align:center",
        "transition:opacity 0.25s ease"
      ].join(";");
      document.body.appendChild(toast);
    }

    toast.innerHTML =
      '<div style="color:#ffd166;font-weight:bold;margin-bottom:3px;">👋 تحية من ' +
      (data.userName || "عضو العزازة") +
      '</div>' +
      '<div style="color:#f1faee;">' +
      (data.msg || "سلام الله عليكم يا أهل العزازة") +
      '</div>';

    toast.style.opacity = "1";
    toast.style.display = "block";

    clearTimeout(window.__azazaGreetingTimer);
    window.__azazaGreetingTimer = setTimeout(() => {
      toast.style.opacity = "0";
      setTimeout(() => {
        if (toast) toast.style.display = "none";
      }, 260);
    }, 3200);
  }

  function ensureGreetingButton() {
    if (document.getElementById("azazaSendGreetingBtn")) return;

    const btn = document.createElement("button");
    btn.type = "button";
    btn.id = "azazaSendGreetingBtn";
    btn.textContent = "👋 إرسال تحية للغرفة";
    btn.style.cssText = [
      "margin:6px auto",
      "display:block",
      "padding:7px 14px",
      "border-radius:10px",
      "border:1px solid #ffd166",
      "background:#153428",
      "color:#ffd166",
      "font-size:12px",
      "font-weight:bold",
      "cursor:pointer"
    ].join(";");

    btn.addEventListener("click", (e) => {
      e.preventDefault();
      const payload = {
        id: "g_" + Date.now() + "_" + Math.random().toString(36).slice(2, 5),
        userName: getMemberName(),
        msg: "سلام الله عليكم يا أهل العزازة النفيعاب 🌿"
      };
      showGreetingToast(payload);
      if (sock) {
        sock.emit("azaza_room_greeting", payload);
      }
    });

    const micCard = document.querySelector(".mic-slot-card");
    const target = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
    target.appendChild(btn);
  }

  if (sock) {
    sock.on("azaza_room_greeting", (data) => {
      showGreetingToast(data);
    });
  }

  setInterval(ensureGreetingButton, 1200);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", ensureGreetingButton);
  } else {
    ensureGreetingButton();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaHomePageTouchesV1) return;
  window.__azazaHomePageTouchesV1 = true;

  function getReaderName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "أهل العزازة"
    ).trim();
  }

  function isLikelyHomePage() {
    return Boolean(document.querySelector("article, .post-card, .card")) || !document.querySelector(".mic-slot-card");
  }

  function ensureHomeWelcomeBanner() {
    if (document.getElementById("azazaHomeWelcomeBanner")) return;
    if (!isLikelyHomePage()) return;

    const banner = document.createElement("div");
    banner.id = "azazaHomeWelcomeBanner";
    banner.style.cssText = [
      "margin:10px 0",
      "padding:12px 14px",
      "border-radius:14px",
      "background:linear-gradient(135deg,#0d281e,#174232)",
      "border:1px solid #ffd166",
      "box-shadow:0 6px 18px rgba(0,0,0,0.28)",
      "color:#f1faee",
      "display:flex",
      "flex-direction:column",
      "gap:8px"
    ].join(";");

    const topRow = document.createElement("div");
    topRow.style.cssText = "display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;";

    const greetTitle = document.createElement("div");
    greetTitle.style.cssText = "font-size:13px;font-weight:bold;color:#ffd166;";
    greetTitle.textContent = "🌿 مرحباً بك في نبض العزازة النفيعاب (" + getReaderName() + ")";

    const subText = document.createElement("div");
    subText.style.cssText = "font-size:11px;color:#b7e4c7;";
    subText.textContent = "منصة تجمع أهل القرية والمغتربين على الخير والنفير والمتابعة المستمرة";

    topRow.appendChild(greetTitle);
    banner.appendChild(topRow);
    banner.appendChild(subText);

    const quickNav = document.createElement("div");
    quickNav.style.cssText = "display:flex;gap:6px;flex-wrap:wrap;margin-top:2px;";

    const jumpTopBtn = document.createElement("button");
    jumpTopBtn.type = "button";
    jumpTopBtn.textContent = "⬆️ بداية الصفحة";
    jumpTopBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #52b788;background:#0e241b;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
    jumpTopBtn.addEventListener("click", () => window.scrollTo({ top: 0, behavior: "smooth" }));

    const jumpNafeerBtn = document.createElement("button");
    jumpNafeerBtn.type = "button";
    jumpNafeerBtn.textContent = "📢 أخبار النفير";
    jumpNafeerBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #ffd166;background:#1a3a2e;color:#ffd166;font-size:11px;font-weight:bold;cursor:pointer;";
    jumpNafeerBtn.addEventListener("click", () => {
      const digest = document.getElementById("azazaNafeerDigestBox");
      if (digest) {
        digest.scrollIntoView({ behavior: "smooth", block: "center" });
      } else {
        window.scrollTo({ top: 0, behavior: "smooth" });
      }
    });

    const jumpBottomBtn = document.createElement("button");
    jumpBottomBtn.type = "button";
    jumpBottomBtn.textContent = "⬇️ أحدث المنشورات";
    jumpBottomBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #52b788;background:#0e241b;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
    jumpBottomBtn.addEventListener("click", () => window.scrollTo({ top: document.body.scrollHeight, behavior: "smooth" }));

    quickNav.appendChild(jumpTopBtn);
    quickNav.appendChild(jumpNafeerBtn);
    quickNav.appendChild(jumpBottomBtn);
    banner.appendChild(quickNav);

    const firstPost = document.querySelector("article, .post-card, .card");
    if (firstPost && firstPost.parentElement) {
      firstPost.parentElement.insertBefore(banner, firstPost);
    } else {
      document.body.insertBefore(banner, document.body.firstChild);
    }
  }

  setInterval(ensureHomeWelcomeBanner, 1200);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", ensureHomeWelcomeBanner);
  } else {
    ensureHomeWelcomeBanner();
  }
})();
</script>


<script>
(function() {
  if (window.__azazaMicCentralClientV1) return;
  window.__azazaMicCentralClientV1 = true;

  const sock = (typeof io === "function") ? io() : null;
  if (!sock) return;

  let latestMics = [];

  function currentMemberName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو العزازة"
    ).trim();
  }

  function paintMicCards(mics) {
    latestMics = Array.isArray(mics) ? mics : [];
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    cards.forEach((card, idx) => {
      const slotNum = idx + 1;
      const item = latestMics.find((m) => Number(m.slot) === slotNum);
      const occupant = item && item.occupant ? item.occupant : null;

      let badge = card.querySelector(".azaza-server-occupant-badge");
      if (!badge) {
        badge = document.createElement("div");
        badge.className = "azaza-server-occupant-badge";
        badge.style.cssText = "margin-top:4px;font-size:11px;font-weight:bold;padding:3px 6px;border-radius:6px;";
        card.appendChild(badge);
      }

      if (occupant) {
        const isMe = occupant.socketId === sock.id;
        badge.textContent = isMe ? ("أنت على المايك (" + occupant.userName + ")") : ("مشغول: " + occupant.userName);
        badge.style.background = isMe ? "#1b4332" : "#4a1919";
        badge.style.color = isMe ? "#d8f3dc" : "#ffc9c9";
        card.dataset.occupiedByOther = isMe ? "0" : "1";
      } else {
        badge.textContent = "متاح";
        badge.style.background = "#102a21";
        badge.style.color = "#95d5b2";
        card.dataset.occupiedByOther = "0";
      }
    });
  }

  document.addEventListener("click", (e) => {
    const btn = e.target && e.target.closest ? e.target.closest("button") : null;
    if (!btn) return;
    const card = btn.closest(".mic-slot-card");
    if (!card) return;

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const slot = cards.indexOf(card) + 1;
    if (slot < 1) return;

    const label = (btn.textContent || "").trim();
    if (label.includes("ترك") || label.includes("نزول")) {
      sock.emit("azaza_mic_leave", { slot });
    } else if (label.includes("أخذ") || label.includes("مايك")) {
      if (card.dataset.occupiedByOther === "1") {
        e.preventDefault();
        e.stopPropagation();
        alert("هذا المايك مشغول حالياً من هاتف آخر.");
        return;
      }
      sock.emit("azaza_mic_take", { slot, userName: currentMemberName() });
    }
  }, true);

  sock.on("connect", () => sock.emit("azaza_mic_request_sync"));
  sock.on("azaza_mic_state", paintMicCards);
  sock.on("azaza_mic_taken_error", (err) => {
    alert("مايك " + (err && err.slot ? err.slot : "") + " مشغول حالياً بواسطة: " + (err && err.occupiedBy ? err.occupiedBy : "مستخدم آخر"));
  });

  sock.emit("azaza_mic_request_sync");
})();
</script>


<script>
(function() {
  if (window.__azazaMicSlotUpdateClientV1) return;
  window.__azazaMicSlotUpdateClientV1 = true;

  const sock = (typeof window.micSocket !== "undefined" && window.micSocket)
    ? window.micSocket
    : ((typeof io === "function") ? io() : null);
  if (!sock) return;

  function applySlots(payload) {
    const list = Array.isArray(payload) ? payload : (payload && Array.isArray(payload.slots) ? payload.slots : null);
    if (!list) return;

    const cards = Array.from(document.querySelectorAll(".mic-slot-card")).slice(0, 5);
    cards.forEach((card, i) => {
      const slot = i + 1;
      const row = list.find((x) => Number(x.slot) === slot);
      const holderName = row ? (row.holderName || (row.occupant && row.occupant.userName) || "") : "";
      const speakerId = row ? (row.speakerId || (row.occupant && row.occupant.socketId) || "") : "";

      card.classList.toggle("occupied", Boolean(holderName));

      let badge = card.querySelector(".azaza-holder-badge");
      if (!badge) {
        badge = document.createElement("div");
        badge.className = "azaza-holder-badge";
        badge.style.cssText = "margin-top:4px;padding:3px 6px;border-radius:6px;font-size:11px;font-weight:bold;text-align:center;";
        card.appendChild(badge);
      }

      if (holderName) {
        const mine = speakerId && sock.id && speakerId === sock.id;
        badge.textContent = mine ? ("🎤 أنت: " + holderName) : ("🔴 مشغول: " + holderName);
        badge.style.background = mine ? "#1b4332" : "#5c1616";
        badge.style.color = mine ? "#d8f3dc" : "#ffe3e3";
        card.dataset.occupiedByOther = mine ? "0" : "1";
      } else {
        badge.textContent = "🟢 متاح";
        badge.style.background = "#0f291f";
        badge.style.color = "#95d5b2";
        card.dataset.occupiedByOther = "0";
      }
    });
  }

  sock.on("mic_slot_update", applySlots);
  sock.on("azaza_mic_state", applySlots);
  sock.on("mic_slot_taken", (d) => {
    if (d && d.holderName) {
      alert("مايك " + d.slot + " مشغول حالياً بواسطة: " + d.holderName);
    }
  });
})();
</script>


<script>
(function() {
  if (window.__azazaAttendanceSlotClientV1) return;
  window.__azazaAttendanceSlotClientV1 = true;

  const sock = (typeof window.micSocket !== "undefined" && window.micSocket)
    ? window.micSocket
    : ((typeof io === "function") ? io() : null);
  if (!sock) return;

  function setAttendanceCount(count) {
    const n = Number(count);
    if (!Number.isFinite(n) || n < 1) return;
    const nodes = Array.from(document.querySelectorAll("div, span, p, strong"));
    nodes.forEach((el) => {
      if (el.children.length > 0) return;
      const t = (el.textContent || "").trim();
      if (/^الحضور\s*:\s*\d+/.test(t)) {
        el.textContent = "الحضور: " + n;
      }
    });
  }

  function findCardBySlot(slotNum) {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    for (const card of cards) {
      const ds = Number(card.dataset.slot || card.getAttribute("data-slot") || 0);
      if (ds === slotNum) return card;
      const txt = (card.textContent || "");
      if (new RegExp("مايك\\s*" + slotNum + "(?!\\d)").test(txt)) return card;
    }
    return null;
  }

  sock.on("attendance_update", (data) => {
    if (data && typeof data.count !== "undefined") setAttendanceCount(data.count);
  });
  sock.on("room_users_count", (count) => setAttendanceCount(count));

  sock.on("mic_slot_update", (payload) => {
    const list = Array.isArray(payload) ? payload : (payload && Array.isArray(payload.slots) ? payload.slots : null);
    if (!list) return;
    list.forEach((row) => {
      const slotNum = Number(row.slot);
      if (slotNum < 1 || slotNum > 5) return;
      const card = findCardBySlot(slotNum);
      if (!card) return;
      const holder = (row.holderName || row.userName || (row.occupant && row.occupant.userName) || "").trim();
      const speakerEl = Array.from(card.querySelectorAll("div, span")).find((el) => (el.textContent || "").includes("المتحدث:"));
      if (holder && speakerEl) {
        speakerEl.textContent = "المتحدث: " + holder;
      }
    });
  });
})();
</script>

</script>
</body>
</html>
INNER_EOF

echo "✅ تم تحديث الملفات بنجاح! جارٍ تشغيل السيرفر..."
node server.js
