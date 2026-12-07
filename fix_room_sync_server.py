with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

sync_block = """
// مزامنة حالة المايكات وعدد الحضور والصوت بين جميع المتصلين
const __azazaRoomState = {
  mics: { 1: null, 2: null, 3: null, 4: null, 5: null },
  users: {}
};

function __azazaBroadcastRoom(targetIo) {
  if (!targetIo || typeof targetIo.emit !== "function") return;
  const listenersCount = Object.keys(__azazaRoomState.users).length;
  targetIo.emit("room_state_sync", {
    mics: __azazaRoomState.mics,
    listenersCount,
    users: Object.values(__azazaRoomState.users)
  });
}

app.get("/api/room-state", (req, res) => {
  res.json({
    ok: true,
    mics: __azazaRoomState.mics,
    listenersCount: Object.keys(__azazaRoomState.users).length,
    users: Object.values(__azazaRoomState.users)
  });
});

if (typeof io !== "undefined" && io && typeof io.on === "function") {
  io.on("connection", (socket) => {
    __azazaRoomState.users[socket.id] = {
      socketId: socket.id,
      userName: "عضو القرية"
    };
    __azazaBroadcastRoom(io);

    socket.on("join_room_sync", (payload) => {
      const p = payload || {};
      __azazaRoomState.users[socket.id] = {
        socketId: socket.id,
        userName: (p.userName || "عضو القرية").trim()
      };
      __azazaBroadcastRoom(io);
    });

    socket.on("mic_slot_update", (data) => {
      const d = data || {};
      const slot = Number(d.slot);
      if (slot >= 1 && slot <= 5) {
        if (d.active) {
          __azazaRoomState.mics[slot] = {
            slot,
            socketId: socket.id,
            speakerId: d.speakerId || socket.id,
            userName: (d.userName || "متحدث").trim(),
            active: true
          };
        } else {
          if (__azazaRoomState.mics[slot] && __azazaRoomState.mics[slot].socketId === socket.id) {
            __azazaRoomState.mics[slot] = null;
          }
        }
      }
      io.emit("mic_slot_update", {
        ...d,
        socketId: socket.id,
        mics: __azazaRoomState.mics,
        listenersCount: Object.keys(__azazaRoomState.users).length
      });
      __azazaBroadcastRoom(io);
    });

    socket.on("webrtc_offer", (data) => {
      const d = data || {};
      if (d.to) {
        io.to(d.to).emit("webrtc_offer", { ...d, from: socket.id });
      } else {
        socket.broadcast.emit("webrtc_offer", { ...d, from: socket.id });
      }
    });

    socket.on("webrtc_answer", (data) => {
      const d = data || {};
      if (d.to) {
        io.to(d.to).emit("webrtc_answer", { ...d, from: socket.id });
      } else {
        socket.broadcast.emit("webrtc_answer", { ...d, from: socket.id });
      }
    });

    socket.on("webrtc_ice", (data) => {
      const d = data || {};
      if (d.to) {
        io.to(d.to).emit("webrtc_ice", { ...d, from: socket.id });
      } else {
        socket.broadcast.emit("webrtc_ice", { ...d, from: socket.id });
      }
    });

    socket.on("disconnect", () => {
      delete __azazaRoomState.users[socket.id];
      for (let s = 1; s <= 5; s++) {
        if (__azazaRoomState.mics[s] && __azazaRoomState.mics[s].socketId === socket.id) {
          __azazaRoomState.mics[s] = null;
        }
      }
      __azazaBroadcastRoom(io);
    });
  });
}
"""

if "__azazaRoomState" not in src:
    src = src + "\n" + sync_block

with open("server.js", "w", encoding="utf-8") as f:
    f.write(src)
print("DONE_ROOM_SYNC_SERVER")
