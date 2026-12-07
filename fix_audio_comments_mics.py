with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

all_fix_js = """
<script>
(function() {
  if (window.__azazaFullAudioCommentMicFix) return;
  window.__azazaFullAudioCommentMicFix = true;

  const sock = (typeof io === "function") ? io() : null;
  const myId = "u_" + Math.random().toString(36).slice(2, 9);

  function getUserName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();
  }

  let localAudioStream = null;
  const peers = {};
  const rtcConfig = {
    iceServers: [{ urls: "stun:stun.l.google.com:19302" }]
  };

  function ensureRemoteAudioEl(peerId) {
    let audio = document.getElementById("azazaRemoteAudio_" + peerId);
    if (!audio) {
      audio = document.createElement("audio");
      audio.id = "azazaRemoteAudio_" + peerId;
      audio.autoplay = true;
      audio.playsInline = true;
      audio.controls = false;
      document.body.appendChild(audio);
    }
    return audio;
  }

  function unlockAllAudios() {
    document.querySelectorAll("audio").forEach((a) => {
      a.muted = false;
      a.volume = 1.0;
      const p = a.play();
      if (p && typeof p.catch === "function") p.catch(() => {});
    });
  }

  async function enableVoiceStream() {
    unlockAllAudios();
    try {
      if (!localAudioStream && navigator.mediaDevices && navigator.mediaDevices.getUserMedia) {
        localAudioStream = await navigator.mediaDevices.getUserMedia({
          audio: {
            echoCancellation: true,
            noiseSuppression: true,
            autoGainControl: true
          },
          video: false
        });
        Object.values(peers).forEach((pc) => {
          localAudioStream.getTracks().forEach((track) => {
            try { pc.addTrack(track, localAudioStream); } catch (e) {}
          });
        });
      }
      if (typeof window.startLiveSoundWave === "function") {
        window.startLiveSoundWave(false);
      }
      return localAudioStream;
    } catch (err) {
      return null;
    }
  }

  function createPeer(remoteId, isInitiator) {
    if (!remoteId || remoteId === myId) return null;
    if (peers[remoteId]) return peers[remoteId];
    const pc = new RTCPeerConnection(rtcConfig);
    peers[remoteId] = pc;

    if (localAudioStream) {
      localAudioStream.getTracks().forEach((track) => {
        try { pc.addTrack(track, localAudioStream); } catch (e) {}
      });
    }

    pc.ontrack = (event) => {
      const audio = ensureRemoteAudioEl(remoteId);
      if (event.streams && event.streams[0]) {
        audio.srcObject = event.streams[0];
      } else {
        audio.srcObject = new MediaStream([event.track]);
      }
      unlockAllAudios();
    };

    pc.onicecandidate = (event) => {
      if (event.candidate && sock) {
        sock.emit("webrtc_ice", { from: myId, to: remoteId, candidate: event.candidate });
      }
    };

    if (isInitiator && sock) {
      pc.createOffer()
        .then((offer) => pc.setLocalDescription(offer).then(() => offer))
        .then((offer) => {
          sock.emit("webrtc_offer", { from: myId, to: remoteId, offer });
        })
        .catch(() => {});
    }

    return pc;
  }

  if (sock) {
    sock.on("webrtc_offer", async (data) => {
      if (!data || data.to !== myId) return;
      await enableVoiceStream();
      const pc = createPeer(data.from, false);
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.offer));
        const answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        sock.emit("webrtc_answer", { from: myId, to: data.from, answer });
      } catch (e) {}
    });

    sock.on("webrtc_answer", async (data) => {
      if (!data || data.to !== myId) return;
      const pc = peers[data.from];
      if (!pc) return;
      try {
        await pc.setRemoteDescription(new RTCSessionDescription(data.answer));
      } catch (e) {}
    });

    sock.on("webrtc_ice", async (data) => {
      if (!data || data.to !== myId || !data.candidate) return;
      const pc = peers[data.from] || createPeer(data.from, false);
      if (!pc) return;
      try {
        await pc.addIceCandidate(new RTCIceCandidate(data.candidate));
      } catch (e) {}
    });

    sock.on("mic_slot_update", (data) => {
      if (data && data.speakerId && data.speakerId !== myId && data.active) {
        enableVoiceStream().then(() => createPeer(data.speakerId, true));
      }
    });
  }

  function getPostKey(card, idx) {
    const attr = card.getAttribute("data-post-id") || card.getAttribute("data-id") || card.id || "";
    if (attr && !attr.startsWith("azaza")) return "azaza_comments_" + attr;
    const titleSnippet = (card.textContent || "").trim().slice(0, 35).replace(/\s+/g, "_");
    return "azaza_comments_" + (titleSnippet || ("card_" + idx));
  }

  function appendCommentToCard(card, postKey, author, text, saveToStorage) {
    let list = card.querySelector(".azaza-comments-output-list");
    if (!list) {
      list = document.createElement("div");
      list.className = "azaza-comments-output-list";
      list.style.cssText = "margin-top:8px;padding:8px;border-radius:8px;background:#091a14;border:1px solid #2d6a4f;display:flex;flex-direction:column;gap:6px;";
      card.appendChild(list);
    }
    const item = document.createElement("div");
    item.style.cssText = "padding:6px 9px;border-radius:7px;background:#143629;border-right:3px solid #ffd166;color:#f1faee;font-size:12px;line-height:1.45;";
    item.innerHTML = `<strong style="color:#ffd166;">${author}:</strong> <span>${text}</span>`;
    list.appendChild(item);

    if (saveToStorage) {
      try {
        const arr = JSON.parse(localStorage.getItem(postKey) || "[]");
        arr.push({ author, text });
        localStorage.setItem(postKey, JSON.stringify(arr));
      } catch (e) {}
    }
  }

  function restoreCommentsForCard(card, postKey) {
    if (card.dataset.azazaCommentsRestored) return;
    card.dataset.azazaCommentsRestored = "1";
    try {
      const arr = JSON.parse(localStorage.getItem(postKey) || "[]");
      arr.forEach((c) => appendCommentToCard(card, postKey, c.author, c.text, false));
    } catch (e) {}
  }

  function wireCommentSendButtons() {
    const cards = Array.from(document.querySelectorAll("article, .post-card, .card, section, .box, div")).filter((el) => {
      const txt = el.textContent || "";
      return (txt.includes("تعليق") || txt.includes("أؤيد")) && el.querySelector("button, input[type='submit']");
    });

    cards.forEach((card, idx) => {
      const postKey = getPostKey(card, idx);
      restoreCommentsForCard(card, postKey);

      const btns = Array.from(card.querySelectorAll("button, input[type='submit']"));
      btns.forEach((btn) => {
        if (btn.dataset.azazaFixedSend) return;
        const label = (btn.textContent || btn.value || "").trim();
        if (label !== "إرسال" && !label.includes("إرسال تعليق") && !label.includes("تعليق")) return;
        if (label.includes("تعليق / رد رسمي")) return;

        btn.dataset.azazaFixedSend = "1";
        btn.style.pointerEvents = "auto";
        btn.style.cursor = "pointer";

        btn.addEventListener("click", async function(ev) {
          const parentBox = btn.closest("form, .comment-box, .reply-box, div") || card;
          const inp =
            parentBox.querySelector("input[type='text'], input:not([type]), textarea") ||
            card.querySelector("input[type='text'], input:not([type]), textarea");

          const text = (inp && inp.value ? inp.value : "").trim();
          if (!text) {
            if (inp) inp.focus();
            return;
          }

          ev.preventDefault();
          ev.stopPropagation();

          const author = getUserName();
          appendCommentToCard(card, postKey, author, text, true);
          if (inp) inp.value = "";

          if (sock) {
            sock.emit("add_comment", { postKey, author, text, comment: text });
          }

          for (const ep of ["/add-comment", "/api/comments", "/api/comment"]) {
            try {
              const r = await fetch(ep, {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ postKey, author, comment: text, text })
              });
              if (r.ok) break;
            } catch (e) {}
          }
        }, true);
      });
    });
  }

  let currentHeldSlot = null;

  function showMicRuleNotice(msg) {
    let n = document.getElementById("azazaMicRuleToast");
    if (!n) {
      n = document.createElement("div");
      n.id = "azazaMicRuleToast";
      n.style.cssText = "position:fixed;bottom:76px;left:12px;right:12px;z-index:99999;padding:10px 12px;border-radius:10px;background:#7f1d1d;color:#fff;font-size:12px;font-weight:bold;text-align:center;border:1px solid #f87171;display:none;";
      document.body.appendChild(n);
    }
    n.textContent = msg;
    n.style.display = "block";
    clearTimeout(window.__azazaMicToastTimer);
    window.__azazaMicToastTimer = setTimeout(() => {
      n.style.display = "none";
    }, 2800);
  }

  function enforceSingleMicRule() {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const me = getUserName();

    cards.forEach((card, i) => {
      const slotNum = i + 1;
      const txt = card.textContent || "";
      const hasLeaveBtn = Array.from(card.querySelectorAll("button")).some((b) =>
        (b.textContent || "").includes("ترك المايك") || (b.textContent || "").includes("نزول")
      );

      if (hasLeaveBtn || txt.includes(me)) {
        currentHeldSlot = slotNum;
      }
    });

    cards.forEach((card, i) => {
      const slotNum = i + 1;
      const btns = Array.from(card.querySelectorAll("button"));
      btns.forEach((btn) => {
        if (btn.dataset.azazaSlotGuardBound) return;
        btn.dataset.azazaSlotGuardBound = "1";

        btn.addEventListener("click", async function(ev) {
          const bText = (btn.textContent || "").trim();
          const isTakeAction = bText.includes("أخذ المايك") || bText.includes("صعود") || bText.includes("دخول المايك");
          const isLeaveAction = bText.includes("ترك المايك") || bText.includes("نزول");

          if (isTakeAction) {
            if (currentHeldSlot !== null && currentHeldSlot !== slotNum) {
              ev.preventDefault();
              ev.stopPropagation();
              showMicRuleNotice("⚠️ أنت على المايك رقم (" + currentHeldSlot + ") حالياً. اتركه أولاً لتنتقل لمايك آخر.");
              return;
            }
            currentHeldSlot = slotNum;
            await enableVoiceStream();
            if (sock) {
              sock.emit("mic_slot_update", { slot: slotNum, speakerId: myId, userName: me, active: true });
            }
            try {
              await fetch("/api/meeting/mic-state", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ slot: slotNum, speakerId: myId, userName: me, active: true })
              });
            } catch (e) {}
          } else if (isLeaveAction) {
            currentHeldSlot = null;
            if (sock) {
              sock.emit("mic_slot_update", { slot: slotNum, speakerId: myId, userName: me, active: false });
            }
            try {
              await fetch("/api/meeting/mic-state", {
                method: "POST",
                headers: { "Content-Type": "application/json" },
                body: JSON.stringify({ slot: slotNum, speakerId: myId, userName: me, active: false })
              });
            } catch (e) {}
          }
        }, true);
      });
    });
  }

  document.addEventListener("click", (e) => {
    const t = (e.target && e.target.textContent) || "";
    if (t.includes("دخول الاجتماع") || t.includes("تفعيل صوت الهاتف") || t.includes("فحص الذبذبة")) {
      enableVoiceStream();
    }
  }, true);

  setInterval(() => {
    wireCommentSendButtons();
    enforceSingleMicRule();
  }, 900);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      wireCommentSendButtons();
      enforceSingleMicRule();
    });
  } else {
    wireCommentSendButtons();
    enforceSingleMicRule();
  }
})();
</script>
"""

if marker in content and "window.__azazaFullAudioCommentMicFix" not in content:
    content = content.replace(marker, all_fix_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_AUDIO_COMMENTS_MICS_FIX")
else:
    print("CHECK_MARKER")
