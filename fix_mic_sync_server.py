with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

sync_block = """
// === Azaza Centralized Mic State Sync ===
(function() {
  if (typeof io === "undefined" || !io || typeof io.on !== "function") return;
  if (global.__azazaMicSyncInitialized) return;
  global.__azazaMicSyncInitialized = true;

  const micSlots = {
    1: null,
    2: null,
    3: null,
    4: null,
    5: null
  };

  function snapshotMics() {
    return Object.keys(micSlots).map((k) => {
      const slot = Number(k);
      return { slot, occupant: micSlots[slot] };
    });
  }

  function releaseSocketMics(socketId) {
    let changed = false;
    for (const slot of Object.keys(micSlots)) {
      const s = Number(slot);
      if (micSlots[s] && micSlots[s].socketId === socketId) {
        micSlots[s] = null;
        changed = true;
      }
    }
    if (changed) {
      io.emit("azaza_mic_state", snapshotMics());
    }
  }

  io.on("connection", (socket) => {
    socket.emit("azaza_mic_state", snapshotMics());

    socket.on("azaza_mic_request_sync", () => {
      socket.emit("azaza_mic_state", snapshotMics());
    });

    socket.on("azaza_mic_take", (payload) => {
      const p = payload || {};
      const slot = Number(p.slot);
      if (!micSlots.hasOwnProperty(slot)) return;

      const userName = String(p.userName || "عضو العزازة").trim().slice(0, 35);
      const current = micSlots[slot];

      if (current && current.socketId !== socket.id) {
        socket.emit("azaza_mic_taken_error", {
          slot,
          occupiedBy: current.userName
        });
        socket.emit("azaza_mic_state", snapshotMics());
        return;
      }

      for (const k of Object.keys(micSlots)) {
        const s = Number(k);
        if (micSlots[s] && micSlots[s].socketId === socket.id) {
          micSlots[s] = null;
        }
      }

      micSlots[slot] = {
        socketId: socket.id,
        userName,
        since: Date.now()
      };

      io.emit("azaza_mic_state", snapshotMics());
    });

    socket.on("azaza_mic_leave", (payload) => {
      const p = payload || {};
      const slot = Number(p.slot);
      if (micSlots.hasOwnProperty(slot) && micSlots[slot] && micSlots[slot].socketId === socket.id) {
        micSlots[slot] = null;
        io.emit("azaza_mic_state", snapshotMics());
      } else {
        releaseSocketMics(socket.id);
      }
    });

    socket.on("disconnect", () => {
      releaseSocketMics(socket.id);
    });
  });
})();
"""

if "Azaza Centralized Mic State Sync" not in src:
    src = src + "\n" + sync_block
    with open("server.js", "w", encoding="utf-8") as f:
        f.write(src)
    print("DONE_MIC_SYNC_SERVER")
else:
    print("ALREADY_HAS_MIC_SYNC_SERVER")
