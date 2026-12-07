with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

client_sync_js = """
<script>
(function() {
  if (window.__azazaLiveRoomSyncV2) return;
  window.__azazaLiveRoomSyncV2 = true;

  const sock = (typeof io === "function") ? io() : null;
  let localStream = null;
  const peerMap = {};
  const rtcOpts = { iceServers: [{ urls: "stun:stun.l.google.com:19302" }] };

  function getMyName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();
  }

  function ensureAudioSink(peerSocketId) {
    let el = document.getElementById("azazaLiveAudio_" + peerSocketId);
    if (!el) {
      el = document.createElement("audio");
      el.id = "azazaLiveAudio_" + peerSocketId;
      el.autoplay = true;
      el.playsInline = true;
      el.muted = false;
      el.volume = 1.0;
      document.body.appendChild(el);
    }
    return el;
  }

  function playAllAudio() {
    document.querySelectorAll("audio").forEach((a) => {
      a.muted = false;
      a.volume = 1.0;
      const pr = a.play();
      if (pr && typeof pr.catch === "function") pr.catch(() => {});
    });
  }

  async function ensureLocalMic() {
    playAllAudio();
    if (localStream) return localStream;
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return null;
    try {
      localStream = await navigator.mediaDevices.getUserMedia({
        audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
        video: false
      });
      Object.values(peerMap).forEach((pc) => {
        localStream.getTracks().forEach((tr) => {
          try { pc.addTrack(tr, localStream); } catch (e) {}
        });
      });
      return localStream;
    } catch (e) {
      return null;
    }
  }

  function getOrCreatePeer(remoteSocketId, makeOffer) {
    if (!remoteSocketId || !sock || remoteSocketId === sock.id) return null;
    if (peerMap[remoteSocketId]) return peerMap[remoteSocketId];

    const pc = new RTCPeerConnection(rtcOpts);
    peerMap[remoteSocketId] = pc;

    if (localStream) {
      localStream.getTracks().forEach((tr) => {
        try { pc.addTrack(tr, localStream); } catch (e) {}
      });
    }

    pc.ontrack = (ev) => {
      const audioEl = ensureAudioSink(remoteSocketId);
      audioEl.srcObject = (ev.streams && ev.streams[0]) ? ev.streams[0] : new MediaStream([ev.track]);
      playAllAudio();
    };

    pc.onicecandidate = (ev) => {
      if (ev.candidate && sock) {
        sock.emit("webrtc_ice", { to: remoteSocketId, candidate: ev.candidate });
      }
    };

    if (makeOffer && sock) {
      pc.createOffer()
        .then((offer) => pc.setLocalDescription(offer).then(() => offer))
        .then((offer) => {
          sock.emit("webrtc_offer", { to: remoteSocketId, offer });
        })
        .catch(() => {});
    }

    return pc;
  }

  function updateListenersCounterUI(count) {
    const safeCount = Number(count || 1);
    let badge = document.getElementById("azazaLiveListenersCountBadge");
    if (!badge) {
      badge = document.createElement("div");
      badge.id = "azazaLiveListenersCountBadge";
      badge.style.cssText = "margin:8px 0;padding:8px 12px;border-radius:10px;background:#102a21;border:1px solid #40916c;color:#d8f3dc;font-size:12px;font-weight:bold;text-align:center;";
      const micSection = document.querySelector(".mic-slot-card")?.parentElement || document.body;
      micSection.insertBefore(badge, micSection.firstChild);
    }
    badge.textContent = "👥 الحضور في الغرفة الآن: " + safeCount;
  }

  function renderMicsStateOnCards(micsObj) {
    if (!micsObj) return;
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    cards.forEach((card, idx) => {
      const slotNum = idx + 1;
      const info = micsObj[slotNum];
      let tag = card.querySelector(".azaza-live-speaker-tag");
      if (!tag) {
        tag = document.createElement("div");
        tag.className = "azaza-live-speaker-tag";
        tag.style.cssText = "margin-top:6px;padding:5px 8px;border-radius:7px;font-size:11px;font-weight:bold;text-align:center;";
        card.appendChild(tag);
      }

      if (info && info.active) {
        tag.style.background = "#1b4332";
        tag.style.color = "#ffd166";
        tag.style.border = "1px solid #52b788";
        tag.textContent = "🎙️ على المايك: " + (info.userName || "متحدث");

        if (sock && info.socketId && info.socketId !== sock.id) {
          ensureLocalMic().then(() => getOrCreatePeer(info.socketId, true));
        }
      } else {
        tag.style.background = "#0b1914";
        tag.style.color = "#95d5b2";
        tag.style.border = "1px solid #2d6a4f";
        tag.textContent = "مايك " + slotNum + " متاح";
      }
    });
  }

  if (sock) {
    const announceJoin = () => {
      sock.emit("join_room_sync", { userName: getMyName() });
    };
    sock.on("connect", announceJoin);
    if (sock.connected) announceJoin();

    sock.on("room_state_sync", (state) => {
      if (!state) return;
      updateListenersCounterUI(state.listenersCount);
      renderMicsStateOnCards(state.mics);
    });

    sock.on("mic_slot_update", (data) => {
      if (!data) return;
      if (typeof data.listenersCount === "number") {
        updateListenersCounterUI(data.listenersCount);
      }
      if (data.mics) {
        renderMicsStateOnCards(data.mics);
      }
      if (data.active && data.socketId && data.socketId !== sock.id) {
        ensureLocalMic().then(() => getOrCreatePeer(data.socketId, true));
      }
    });

    sock.on("webrtc_offer", async (data) => {
      if (!data || !data.from || data.from === sock.id) return;
      await ensureLocalMic();
      const pc = getOrCreatePeer(data.from, false);
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.offer));
        const ans = await pc.createAnswer();
        await pc.setLocalDescription(ans);
        sock.emit("webrtc_answer", { to: data.from, answer: ans });
      } catch (e) {}
    });

    sock.on("webrtc_answer", async (data) => {
      if (!data || !data.from || data.from === sock.id) return;
      const pc = peerMap[data.from];
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.answer));
      } catch (e) {}
    });

    sock.on("webrtc_ice", async (data) => {
      if (!data || !data.from || !data.candidate) return;
      const pc = peerMap[data.from] || getOrCreatePeer(data.from, false);
      if (!pc) return;
      try {
        await pc.addIceCandidate(new RTCIceCandidate(data.candidate));
      } catch (e) {}
    });
  }

  document.addEventListener("click", () => {
    playAllAudio();
  }, { passive: true });

  setInterval(() => {
    if (sock && sock.connected) {
      sock.emit("join_room_sync", { userName: getMyName() });
    }
    playAllAudio();
  }, 4000);
})();
</script>
"""

if marker in content and "window.__azazaLiveRoomSyncV2" not in content:
    content = content.replace(marker, client_sync_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_ROOM_SYNC_CLIENT")
else:
    print("CHECK_CLIENT_MARKER")
