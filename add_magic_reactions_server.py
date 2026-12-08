with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

magic_reactions_server = """
if (typeof io !== "undefined" && io && typeof io.on === "function") {
  io.on("connection", (socket) => {
    socket.on("azaza_magic_reaction", (payload) => {
      const p = payload || {};
      io.emit("azaza_magic_reaction", {
        emoji: (p.emoji || "✨").toString().slice(0, 4),
        id: "react_" + Date.now() + "_" + Math.random().toString(36).slice(2, 6)
      });
    });
  });
}
"""

if "azaza_magic_reaction" not in src:
    src = src + "\n" + magic_reactions_server

with open("server.js", "w", encoding="utf-8") as f:
    f.write(src)
print("DONE_MAGIC_REACTIONS_SERVER")
