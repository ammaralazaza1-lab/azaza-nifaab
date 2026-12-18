with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

block = """
// === Azaza Attendance & Exact Slot Sync ===
(function() {
  if (typeof io === "undefined" || !io || typeof io.on !== "function") return;
  if (global.__azazaAttendanceSlotFixV1) return;
  global.__azazaAttendanceSlotFixV1 = true;

  const onlineUsers = new Map();

  function emitAttendance() {
    const count = io.engine && typeof io.engine.clientsCount === "number"
      ? io.engine.clientsCount
      : onlineUsers.size;
    io.emit("attendance_update", { count, users: Array.from(onlineUsers.values()) });
    io.emit("room_users_count", count);
  }

  io.on("connection", (socket) => {
    onlineUsers.set(socket.id, { id: socket.id, joinedAt: Date.now() });
    emitAttendance();

    socket.on("disconnect", () => {
      onlineUsers.delete(socket.id);
      emitAttendance();
    });
  });

  setInterval(emitAttendance, 4000);
})();
"""

if "Azaza Attendance & Exact Slot Sync" not in src:
    src = src + "\n" + block
    with open("server.js", "w", encoding="utf-8") as f:
        f.write(src)
    print("DONE_ATTENDANCE_SERVER")
