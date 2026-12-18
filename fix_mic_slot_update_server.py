with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

block = """
// === Azaza mic_slot_update Exact Bridge ===
(function() {
  if (typeof io === "undefined" || !io || typeof io.on !== "function") return;
  if (global.__azazaMicSlotUpdateBridge) return;
  global.__azazaMicSlotUpdateBridge = true;

  const slots = global.__azazaMicSlots || { 1: null, 2: null, 3: null, 4: null, 5: null };
  global.__azazaMicSlots = slots;

  function broadcastSlots(lastChange) {
    const list = [1, 2, 3, 4, 5].map((slot) => ({
      slot,
      holderName: slots[slot] ? slots[slot].userName : "",
      speakerId: slots[slot] ? slots[slot].socketId : "",
      active: Boolean(slots[slot]),
      occupant: slots[slot] || null
    }));
    io.emit("mic_slot_update", {
      slots: list,
      ...(lastChange || {})
    });
    io.emit("azaza_mic_state", list);
  }

  io.on("connection", (socket) => {
    broadcastSlots({ syncOnly: true });

    socket.on("take_mic", (data) => {
      const d = (data && typeof data === "object") ? data : {};
      const slot = Number(d.slot || 1);
      if (slot < 1 || slot > 5) return;

      const current = slots[slot];
      if (current && current.socketId !== socket.id) {
        socket.emit("mic_slot_taken", { slot, holderName: current.userName });
        broadcastSlots({ rejected: true, slot });
        return;
      }

      const userName = String(d.userName || d.name || "عضو العزازة").trim().slice(0, 35);
      for (const k of [1, 2, 3, 4, 5]) {
        if (slots[k] && slots[k].socketId === socket.id) slots[k] = null;
      }

      slots[slot] = { socketId: socket.id, userName, since: Date.now() };
      broadcastSlots({ slot, speakerId: socket.id, holderName: userName, active: true });
    });

    socket.on("leave_mic", (data) => {
      const d = (data && typeof data === "object") ? data : {};
      const slot = Number(d.slot || 0);
      let changed = false;

      if (slot >= 1 && slot <= 5 && slots[slot] && slots[slot].socketId === socket.id) {
        slots[slot] = null;
        changed = true;
      } else {
        for (const k of [1, 2, 3, 4, 5]) {
          if (slots[k] && slots[k].socketId === socket.id) {
            slots[k] = null;
            changed = true;
          }
        }
      }
      if (changed) broadcastSlots({ slot, active: false });
    });

    socket.on("disconnect", () => {
      let changed = false;
      for (const k of [1, 2, 3, 4, 5]) {
        if (slots[k] && slots[k].socketId === socket.id) {
          slots[k] = null;
          changed = true;
        }
      }
      if (changed) broadcastSlots({ active: false });
    });
  });
})();
"""

if "Azaza mic_slot_update Exact Bridge" not in src:
    src = src + "\n" + block
    with open("server.js", "w", encoding="utf-8") as f:
        f.write(src)
    print("DONE_MIC_SLOT_UPDATE_SERVER")
