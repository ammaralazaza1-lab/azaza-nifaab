with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

greeting_js = """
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
"""

if marker in content and "window.__azazaRoomGreetingV1" not in content:
    content = content.replace(marker, greeting_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_ROOM_GREETING_CLIENT")
else:
    print("CHECK_ROOM_GREETING_MARKER")
