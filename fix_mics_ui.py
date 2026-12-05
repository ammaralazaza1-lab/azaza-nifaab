with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

mics_fix_js = """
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
"""

if marker in content and "window.__azazaMicsUiFix" not in content:
    content = content.replace(marker, mics_fix_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_MICS_UI_FIX")
else:
    print("CHECK_MICS_MARKER")
