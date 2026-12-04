const fs = require('fs');
let html = fs.readFileSync('views/index.ejs', 'utf8');

const extraStyles = `
        .pinned-highlight-box {
            background: linear-gradient(90deg, rgba(229, 169, 34, 0.2), rgba(24, 165, 114, 0.16));
            border: 1px solid var(--gold);
            border-right: 4px solid var(--gold);
            border-radius: 4px;
            padding: 8px 10px;
            margin-bottom: 10px;
            font-size: 0.78em;
            color: #fff3c4;
        }
        .wa-share-btn {
            background: #123c2d;
            border: 1px solid var(--emerald);
            color: #72ffca;
            padding: 5px 9px;
            border-radius: 3px;
            font-size: 0.78em;
            cursor: pointer;
            font-family: inherit;
        }
        .hand-requests-strip {
            background: #271f0b;
            border: 1px solid var(--gold);
            border-radius: 4px;
            padding: 6px 8px;
            margin-bottom: 7px;
            font-size: 0.72em;
            color: #ffe89e;
        }
        .apk-guide-card {
            background: var(--card-bg);
            border: 1px solid var(--border);
            border-right: 4px solid var(--emerald);
            border-radius: 4px;
            padding: 10px 12px;
            margin-top: 10px;
        }
        .apk-guide-list {
            margin: 6px 0 0;
            padding-right: 18px;
            color: var(--text-dim);
            font-size: 0.78em;
            line-height: 1.6;
        }
`;

if (!html.includes('pinned-highlight-box')) {
  html = html.replace('</style>', extraStyles + '\n    </style>');
}

const pinnedBannerSnippet = `
            <% const pinnedPost = news.find(p => p.pinned); %>
            <% if (pinnedPost) { %>
                <div class="pinned-highlight-box">
                    📌 <strong>إعلان مثبّت:</strong> <%= pinnedPost.title %> — <span style="color:var(--text-dim);"><%= pinnedPost.author %></span>
                </div>
            <% } %>
`;

if (!html.includes('pinned-highlight-box')) {
  html = html.replace(
    '<div id="allPostsContainer">',
    pinnedBannerSnippet + '\n            <div id="allPostsContainer">'
  );
}

if (!html.includes('sharePostWhatsApp(')) {
  html = html.replace(
    '<button type="submit" class="react-btn">👍 أؤيد / مبارك (<%= item.likes || 0 %>)</button>\n                            </form>',
    '<button type="submit" class="react-btn">👍 أؤيد / مبارك (<%= item.likes || 0 %>)</button>\n                            </form>\n                            <button type="button" class="wa-share-btn" onclick="sharePostWhatsApp(<%- JSON.stringify(item.title) %>, <%- JSON.stringify(item.category) %>)">📤 مشاركة واتساب</button>'
  );
}

if (!html.includes('id="requestMicBtn"')) {
  html = html.replace(
    '<button type="button" id="toggleListenBtn" class="mini-btn gold" onclick="toggleRoomListening()">🔊 سماع</button>',
    '<button type="button" id="toggleListenBtn" class="mini-btn gold" onclick="toggleRoomListening()">🔊 سماع</button>\n                    <button type="button" id="requestMicBtn" class="mini-btn gold" onclick="toggleMicRequest()">✋ طلب مايك</button>'
  );
}

if (!html.includes('id="handRequestsBox"')) {
  html = html.replace(
    '<div class="mics-grid" id="micsGridContainer"></div>',
    '<div class="hand-requests-strip" id="handRequestsBox" style="display:none;"><div style="font-weight:bold; margin-bottom:4px;">✋ طلبات التكلم المرفوعة لمدير مايك 1:</div><div id="handRequestsList" style="display:flex; flex-wrap:wrap; gap:4px;"></div></div>\n            <div class="mics-grid" id="micsGridContainer"></div>'
  );
}

const publishExtrasHtml = `
            <div class="rect-card expat-border">
                <h3 style="margin-top:0; color:var(--gold); font-size:0.95em;">💡 اقتراحات وتواصل مع المصمم</h3>
                <p style="margin:0 0 8px; font-size:0.8em; color:var(--text-dim); line-height:1.5;">
                    مصمم عمار العزازه — تواصل معه لإضافة اقتراح: <strong style="color:#ffe69c;" dir="ltr">0118988863</strong>
                </p>
                <div class="designer-contact-actions" style="margin-top:0;">
                    <a href="tel:0118988863" class="contact-pill-link">📞 اتصال: <span dir="ltr">0118988863</span></a>
                    <a href="https://wa.me/249118988863" target="_blank" rel="noopener" class="contact-pill-link wa">💬 واتساب الاقتراحات</a>
                </div>
            </div>

            <div class="apk-guide-card">
                <div style="font-size:0.86em; font-weight:bold; color:#6ef2be;">📲 تثبيت التطبيق على الهاتف (APK)</div>
                <ul class="apk-guide-list">
                    <li>بعد رفع المنصة على رابط أونلاين آمن (<strong>HTTPS</strong>) وتغليفها في ملف <strong>APK</strong>، ثبّت الملف على هاتفك.</li>
                    <li>اسمح للتطبيق بالوصول إلى <strong>الميكروفون</strong> ليعمل البث الصوتي المباشر في غرفة الاجتماع.</li>
                    <li>سجّل اسمك وصفتك (مغترب / داخل العزازة النفيعاب / لجنة) لتظهر مشاركاتك وتفاعلاتك للجميع.</li>
                </ul>
            </div>
`;

if (!html.includes('apk-guide-card')) {
  html = html.replace(
    '</div>\n        </div>\n\n    </div>\n\n    <div class="bottom-nav">',
    publishExtrasHtml + '\n        </div>\n\n    </div>\n\n    <div class="bottom-nav">'
  );
}

if (!html.includes('function sharePostWhatsApp')) {
  html = html.replace(
    'function toggleNafeerFields() {',
    `function sharePostWhatsApp(title, category) {
            const msg = encodeURIComponent('📌 [' + category + '] — ' + title + '\\nمنصة نبض العزازة النفيعاب');
            window.open('https://wa.me/?text=' + msg, '_blank', 'noopener');
        }
        function toggleMicRequest() {
            const userLabel = getCurrentUserLabel();
            if (!userLabel) {
                alert('يرجى تسجيل اسمك أولاً من تبويب "نشر / هويتي" لرفع طلب المايك.');
                return;
            }
            const alreadyRequested = Array.isArray(lastMeetingState.handRequests) && lastMeetingState.handRequests.includes(userLabel);
            meetingAction(alreadyRequested ? 'cancel_request_mic' : 'request_mic');
        }
        function toggleNafeerFields() {`
  );
}

if (!html.includes('handRequestsList')) {
  html = html.replace(
    'const list = document.getElementById(\'attendeesListContainer\');',
    `const currentUserLabel = getCurrentUserLabel();
            const reqBtn = document.getElementById('requestMicBtn');
            const reqs = Array.isArray(state.handRequests) ? state.handRequests : [];
            if (reqBtn) {
                const iRequested = currentUserLabel && reqs.includes(currentUserLabel);
                reqBtn.textContent = iRequested ? '✋ إلغاء الطلب' : '✋ طلب مايك';
            }
            const reqBox = document.getElementById('handRequestsBox');
            const reqList = document.getElementById('handRequestsList');
            if (reqBox && reqList) {
                if (reqs.length > 0) {
                    reqBox.style.display = 'block';
                    reqList.innerHTML = '';
                    reqs.forEach(person => {
                        const freeMic = orderedMics.find(m => !m.locked && !m.holder);
                        const safePerson = person.replace(/'/g, '');
                        const grantBtn = (isHost && freeMic)
                            ? '<button class="mini-btn green" onclick="meetingAction(\\'invite_mic\\', ' + freeMic.slot + ', \\'' + safePerson + '\\')">إتاحة مايك ' + freeMic.slot + '</button>'
                            : '';
                        reqList.innerHTML += '<div class="attendee-badge"><span>✋ ' + person + '</span>' + grantBtn + '</div>';
                    });
                } else {
                    reqBox.style.display = 'none';
                }
            }
            const list = document.getElementById('attendeesListContainer');`
  );
}

fs.writeFileSync('views/index.ejs', html, 'utf8');
console.log('FIX_OK');
