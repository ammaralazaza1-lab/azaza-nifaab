with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

voice_js = """
<script src="/socket.io/socket.io.js"></script>
<script>
(function() {
  if (window.__azazaVoiceInit) return;
  window.__azazaVoiceInit = true;

  const voiceSocket = typeof io === "function" ? io() : null;
  const rtcConfig = {
    iceServers: [
      { urls: "stun:stun.l.google.com:19302" },
      { urls: "stun:stun1.l.google.com:19302" }
    ]
  };

  let peerConnections = {};
  let remoteAudios = {};
  let isBroadcasting = false;

  function ensureRemoteAudio(peerId) {
    if (!remoteAudios[peerId]) {
      const audio = document.createElement("audio");
      audio.autoplay = true;
      audio.playsInline = true;
      audio.id = "remote-audio-" + peerId;
      document.body.appendChild(audio);
      remoteAudios[peerId] = audio;
    }
    return remoteAudios[peerId];
  }

  function createPeer(peerId, initiator) {
    if (peerConnections[peerId]) return peerConnections[peerId];
    const pc = new RTCPeerConnection(rtcConfig);
    peerConnections[peerId] = pc;

    if (window.localAudioStream) {
      window.localAudioStream.getTracks().forEach(track => {
        pc.addTrack(track, window.localAudioStream);
      });
    }

    pc.onicecandidate = (event) => {
      if (event.candidate && voiceSocket) {
        voiceSocket.emit("voice_ice", {
          to: peerId,
          candidate: event.candidate
        });
      }
    };

    pc.ontrack = (event) => {
      const audioEl = ensureRemoteAudio(peerId);
      if (event.streams && event.streams[0]) {
        audioEl.srcObject = event.streams[0];
        audioEl.play().catch(() => {});
      }
    };

    pc.onconnectionstatechange = () => {
      if (["disconnected", "failed", "closed"].includes(pc.connectionState)) {
        closePeer(peerId);
      }
    };

    if (initiator && voiceSocket) {
      pc.createOffer()
        .then(offer => pc.setLocalDescription(offer).then(() => offer))
        .then(offer => {
          voiceSocket.emit("voice_offer", {
            to: peerId,
            offer: offer,
            userName: (typeof getCurrentUserLabel === "function" ? getCurrentUserLabel() : "مستخدم")
          });
        })
        .catch(() => {});
    }

    return pc;
  }

  function closePeer(peerId) {
    if (peerConnections[peerId]) {
      try { peerConnections[peerId].close(); } catch (e) {}
      delete peerConnections[peerId];
    }
    if (remoteAudios[peerId]) {
      try { remoteAudios[peerId].remove(); } catch (e) {}
      delete remoteAudios[peerId];
    }
  }

  async function startVoiceBroadcast() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      alert("المتصفح لا يدعم الوصول إلى الميكروفون.");
      return false;
    }
    try {
      if (!window.localAudioStream) {
        window.localAudioStream = await navigator.mediaDevices.getUserMedia({ audio: true, video: false });
      }
      window.localAudioStream.getAudioTracks().forEach(t => t.enabled = true);
      isBroadcasting = true;

      const statusEl = document.getElementById("voiceHardwareStatus");
      if (statusEl) statusEl.textContent = "الميكروفون مفعل (بث مباشر) 🟢";

      if (voiceSocket) {
        voiceSocket.emit("voice_broadcaster_ready", {
          userName: (typeof getCurrentUserLabel === "function" ? getCurrentUserLabel() : "مستخدم")
        });
      }
      return true;
    } catch (err) {
      alert("تعذر الوصول للميكروفون. يرجى السماح بإذن الميكروفون من الإعدادات.");
      return false;
    }
  }

  function stopVoiceBroadcast() {
    isBroadcasting = false;
    if (window.localAudioStream) {
      window.localAudioStream.getAudioTracks().forEach(t => t.enabled = false);
    }
    if (voiceSocket) {
      voiceSocket.emit("voice_stop");
    }
    const statusEl = document.getElementById("voiceHardwareStatus");
    if (statusEl) statusEl.textContent = "الميكروفون متوقف 🔴";
  }

  const origEnableMic = window.enableBrowserMic;
  window.enableBrowserMic = async function() {
    if (typeof origEnableMic === "function") {
      try { await origEnableMic(); } catch (e) {}
    }
    return await startVoiceBroadcast();
  };

  if (voiceSocket) {
    voiceSocket.on("voice_broadcaster_ready", (info) => {
      const broadcasterId = info && (info.broadcasterId || info.from || info.id);
      if (broadcasterId && broadcasterId !== voiceSocket.id) {
        ensureRemoteAudio(broadcasterId);
      }
    });

    voiceSocket.on("voice_offer", async ({ from, offer }) => {
      if (!from || !offer) return;
      const pc = createPeer(from, false);
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(offer));
        const answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        voiceSocket.emit("voice_answer", { to: from, answer: answer });
      } catch (e) {}
    });

    voiceSocket.on("voice_answer", async ({ from, answer }) => {
      if (!from || !answer || !peerConnections[from]) return;
      try {
        await peerConnections[from].setRemoteDescription(new RTCSessionDescription(answer));
      } catch (e) {}
    });

    voiceSocket.on("voice_ice", async ({ from, candidate }) => {
      if (!from || !candidate) return;
      const pc = peerConnections[from] || createPeer(from, false);
      try {
        await pc.addIceCandidate(new RTCIceCandidate(candidate));
      } catch (e) {}
    });

    voiceSocket.on("voice_stop", ({ broadcasterId }) => {
      if (broadcasterId) closePeer(broadcasterId);
    });
  }

  const origMeetingAction = window.meetingAction;
  if (typeof origMeetingAction === "function") {
    window.meetingAction = async function(action, slot, target) {
      if (action === "take_mic" || action === "join_mic" || action === "speak") {
        await startVoiceBroadcast();
      } else if (action === "leave_mic" || action === "down_mic") {
        stopVoiceBroadcast();
      }
      return origMeetingAction.apply(this, arguments);
    };
  }
})();
</script>
"""

if marker in content and "window.__azazaVoiceInit" not in content:
    content = content.replace(marker, voice_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_INJECT")
else:
    print("CHECK_MARKER")
