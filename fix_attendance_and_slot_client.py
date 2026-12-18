with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

js = """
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
      if (/^الحضور\\s*:\\s*\\d+/.test(t)) {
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
      if (new RegExp("مايك\\\\s*" + slotNum + "(?!\\\\d)").test(txt)) return card;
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
"""

if marker in content and "window.__azazaAttendanceSlotClientV1" not in content:
    content = content.replace(marker, js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_ATTENDANCE_CLIENT")
