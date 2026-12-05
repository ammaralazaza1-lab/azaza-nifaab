with open("server.js", "r", encoding="utf-8", errors="ignore") as f:
    src = f.read()

target = "app.get('/api/meeting'"
if target not in src:
    target = 'app.get("/api/meeting"'

meeting_routes = """
app.post('/api/meeting/join', (req, res) => {
  const userName = (req.body && req.body.userName) ? String(req.body.userName).trim() : 'عضو القرية';
  res.json({ ok: true, joined: userName });
});

app.post('/api/meeting/leave', (req, res) => {
  const userName = (req.body && req.body.userName) ? String(req.body.userName).trim() : 'عضو القرية';
  res.json({ ok: true, left: userName });
});

app.post('/api/meeting/request-mic', (req, res) => {
  const body = req.body || {};
  res.json({ ok: true, requested: true, slot: body.slot || 1, userName: body.userName || 'عضو القرية' });
});

app.post('/api/meeting/host-control', (req, res) => {
  const body = req.body || {};
  res.json({ ok: true, action: body.action || 'update', slot: body.slot || null, by: body.by || 'المشرف' });
});

"""

if "/api/meeting/host-control" not in src and target in src:
    src = src.replace(target, meeting_routes + target, 1)
    with open("server.js", "w", encoding="utf-8") as f:
        f.write(src)
    print("DONE_SERVER_MEETING_ROUTES")
else:
    print("CHECK_SERVER_TARGET")
