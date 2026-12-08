with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

greeting_server = """
if (typeof io !== "undefined" && io && typeof io.on === "function") {
  io.on("connection", (socket) => {
    socket.on("azaza_room_greeting", (payload) => {
      const p = payload || {};
      const msg = (p.msg || "سلام الله عليكم يا أهل العزازة").toString().trim().slice(0, 120);
      io.emit("azaza_room_greeting", {
        userName: (p.userName || "عضو العزازة").toString().trim().slice(0, 40),
        msg,
        id: "greet_" + Date.now() + "_" + Math.random().toString(36).slice(2, 6)
      });
    });
  });
}
"""

if "azaza_room_greeting" not in src:
    src = src + "\n" + greeting_server

with open("server.js", "w", encoding="utf-8") as f:
    f.write(src)
print("DONE_ROOM_GREETING_SERVER")
