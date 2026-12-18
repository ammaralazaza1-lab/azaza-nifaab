with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

js = """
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
"""

if marker in content and "window.__azazaMicSlotUpdateClientV1" not in content:
    content = content.replace(marker, js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_MIC_SLOT_UPDATE_CLIENT")
