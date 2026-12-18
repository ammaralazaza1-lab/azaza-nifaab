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


// === Azaza Attendance & Exact Slot Sync ===
(function() {
  if (typeof io === "undefined" || !io || typeof io.on !== "function") return;
  if (global.__azazaAttendanceSlotFixV1) return;
  global.__azazaAttendanceSlotFixV1 = true;

  const onlineUsers = new Map();

  function emitAttendance() {
    const count = io.engine && typeof io.engine.clientsCount === "number"
      ? io.engine.clientsCount
      : onlineUsers.size;
    io.emit("attendance_update", { count, users: Array.from(onlineUsers.values()) });
    io.emit("room_users_count", count);
  }

  io.on("connection", (socket) => {
    onlineUsers.set(socket.id, { id: socket.id, joinedAt: Date.now() });
    emitAttendance();

    socket.on("disconnect", () => {
      onlineUsers.delete(socket.id);
      emitAttendance();
    });
  });

  setInterval(emitAttendance, 4000);
})();
