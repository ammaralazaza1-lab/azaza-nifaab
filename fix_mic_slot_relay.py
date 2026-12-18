with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

relay_block = """
// === Azaza mic_slot_update Relay & Holder Lock ===
(function() {
  if (typeof io === "undefined" || !io || typeof io.on !== "function") return;
  if (global.__azazaMicSlotRelayV2) return;
  global.__azazaMicSlotRelayV2 = true;

  const slots = global.__azazaMicSlots || { 1: null, 2: null, 3: null, 4: null, 5: null };
  global.__azazaMicSlots = slots;

  function buildPayload(slot, active, userName, speakerId) {
    const list = [1, 2, 3, 4, 5].map((s) => ({
      slot: s,
      holderName: slots[s] ? slots[s].userName : "",
      userName: slots[s] ? slots[s].userName : "",
      speakerId: slots[s] ? slots[s].socketId : "",
      active: Boolean(slots[s]),
      occupant: slots[s] || null
    }));
    return {
      slot,
      active: Boolean(active),
      holderName: userName || "",
      userName: userName || "",
      speakerId: speakerId || "",
      slots: list
    };
  }

  io.on("connection", (socket) => {
    socket.emit("mic_slot_update", buildPayload(0, false, "", ""));

    socket.on("mic_slot_update", (data) => {
      const d = (data && typeof data === "object") ? data : {};
      const slot = Number(d.slot || 1);
      if (slot < 1 || slot > 5) return;

      const active = Boolean(d.active);
      const rawName = String(d.userName || d.holderName || d.name || "").trim().slice(0, 35);

      if (active) {
        const current = slots[slot];
        if (current && current.socketId && current.socketId !== socket.id && d.force !== true) {
          socket.emit("mic_slot_update", buildPayload(slot, true, current.userName, current.socketId));
          return;
        }
        for (const k of [1, 2, 3, 4, 5]) {
          if (slots[k] && slots[k].socketId === socket.id) slots[k] = null;
        }
        const finalName = rawName || (current && current.userName) || "عضو العزازة";
        slots[slot] = { socketId: socket.id, userName: finalName, since: Date.now() };
        io.emit("mic_slot_update", buildPayload(slot, true, finalName, socket.id));
      } else {
        if (slots[slot] && slots[slot].socketId === socket.id) {
          slots[slot] = null;
        }
        io.emit("mic_slot_update", buildPayload(slot, false, "", ""));
      }
    });

    socket.on("disconnect", () => {
      let changed = false;
      for (const k of [1, 2, 3, 4, 5]) {
        if (slots[k] && slots[k].socketId === socket.id) {
          slots[k] = null;
          changed = true;
        }
      }
      if (changed) {
        io.emit("mic_slot_update", buildPayload(0, false, "", ""));
      }
    });
  });
})();
"""

if "Azaza mic_slot_update Relay & Holder Lock" not in src:
    src = src + "\n" + relay_block
    with open("server.js", "w", encoding="utf-8") as f:
        f.write(src)
    print("DONE_MIC_SLOT_RELAY")
