with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

client_sync_js = """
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
"""

if marker in content and "window.__azazaMicCentralClientV1" not in content:
    content = content.replace(marker, client_sync_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_MIC_SYNC_CLIENT")
else:
    print("CHECK_MIC_SYNC_CLIENT_MARKER")
