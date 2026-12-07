with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

extra_routes = """
app.post('/api/comments', (req, res) => {
  const b = req.body || {};
  res.json({
    ok: true,
    postId: b.postId || b.id || '',
    author: b.author || 'عضو القرية',
    comment: b.comment || b.text || ''
  });
});

app.post('/api/meeting/mic-state', (req, res) => {
  const b = req.body || {};
  res.json({ ok: true, state: b });
});
"""

if "/api/meeting/mic-state" not in src:
    target = "app.get('/api/meeting'"
    if target not in src:
        target = 'app.get("/api/meeting"'
    if target in src:
        src = src.replace(target, extra_routes + "\n" + target, 1)

io_relay = """
if (typeof io !== 'undefined' && io && typeof io.on === 'function') {
  io.on('connection', (socket) => {
    socket.on('webrtc_offer', (data) => socket.broadcast.emit('webrtc_offer', data));
    socket.on('webrtc_answer', (data) => socket.broadcast.emit('webrtc_answer', data));
    socket.on('webrtc_ice', (data) => socket.broadcast.emit('webrtc_ice', data));
    socket.on('mic_slot_update', (data) => socket.broadcast.emit('mic_slot_update', data));
    socket.on('add_comment', (data) => socket.broadcast.emit('add_comment', data));
  });
}
"""

if "webrtc_offer" not in src:
    src = src + "\n" + io_relay

with open("server.js", "w", encoding="utf-8") as f:
    f.write(src)
print("DONE_SERVER_ALL_FIXES")
