with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

sound_wave_js = """
<script>
(function() {
  if (window.__azazaSoundWaveFeatureV2) return;
  window.__azazaSoundWaveFeatureV2 = true;

  const AudioCtx = window.AudioContext || window.webkitAudioContext;
  let audioCtx = null;
  let micStream = null;
  let micAnalyser = null;
  let micFreqData = null;
  const streamAnalysers = new Map();

  function wakeAudioCtx() {
    if (!AudioCtx) return null;
    if (!audioCtx) audioCtx = new AudioCtx();
    if (audioCtx.state === "suspended") {
      audioCtx.resume().catch(() => {});
    }
    return audioCtx;
  }

  async function captureMicForWave() {
    if (micAnalyser || !navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return;
    try {
      const ctx = wakeAudioCtx();
      if (!ctx) return;
      if (!micStream) {
        micStream = await navigator.mediaDevices.getUserMedia({ audio: true, video: false });
      }
      const src = ctx.createMediaStreamSource(micStream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 128;
      analyser.smoothingTimeConstant = 0.7;
      src.connect(analyser);
      micAnalyser = analyser;
      micFreqData = new Uint8Array(analyser.frequencyBinCount);
    } catch (e) {}
  }

  function scanRemoteAudiosForWave() {
    const ctx = wakeAudioCtx();
    if (!ctx) return;
    document.querySelectorAll("audio").forEach((el) => {
      if (!el.srcObject || streamAnalysers.has(el)) return;
      try {
        const src = ctx.createMediaStreamSource(el.srcObject);
        const analyser = ctx.createAnalyser();
        analyser.fftSize = 128;
        analyser.smoothingTimeConstant = 0.7;
        src.connect(analyser);
        streamAnalysers.set(el, {
          analyser,
          arr: new Uint8Array(analyser.frequencyBinCount)
        });
      } catch (e) {}
    });
  }

  function getCurrentVoiceLevel() {
    let level = 0;
    if (micAnalyser && micFreqData) {
      micAnalyser.getByteFrequencyData(micFreqData);
      let s = 0;
      for (let i = 0; i < micFreqData.length; i++) s += micFreqData[i];
      level = Math.max(level, s / micFreqData.length);
    }
    streamAnalysers.forEach((item) => {
      item.analyser.getByteFrequencyData(item.arr);
      let s = 0;
      for (let i = 0; i < item.arr.length; i++) s += item.arr[i];
      level = Math.max(level, s / item.arr.length);
    });
    return level;
  }

  function ensureWaveBar(card, index) {
    let wave = card.querySelector(".azaza-sound-wave-meter");
    if (!wave) {
      wave = document.createElement("div");
      wave.className = "azaza-sound-wave-meter";
      wave.style.cssText = [
        "margin-top:6px",
        "padding:6px 8px",
        "border-radius:10px",
        "background:radial-gradient(circle at center,#143629,#081711)",
        "border:1px solid #2d6a4f",
        "display:flex",
        "align-items:center",
        "justify-content:center",
        "gap:4px",
        "height:28px"
      ].join(";");

      for (let k = 0; k < 11; k++) {
        const seg = document.createElement("span");
        seg.className = "azaza-wave-seg";
        seg.style.cssText = [
          "display:inline-block",
          "width:3px",
          "height:4px",
          "border-radius:999px",
          "background:#52b788",
          "transition:height 0.1s ease,background 0.12s ease"
        ].join(";");
        wave.appendChild(seg);
      }

      const tag = document.createElement("span");
      tag.className = "azaza-wave-status";
      tag.style.cssText = "margin-right:6px;font-size:10px;font-weight:bold;color:#95d5b2;";
      tag.textContent = "مايك " + (index + 1);
      wave.appendChild(tag);
      card.appendChild(wave);
    }
    return wave;
  }

  function tickSoundWave() {
    scanRemoteAudiosForWave();
    const lvl = getCurrentVoiceLevel();
    const talking = lvl > 9;
    const t = performance.now() / 135;

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    cards.forEach((card, idx) => {
      const txt = card.textContent || "";
      const activeMic = txt.includes("على المايك:") || txt.includes("ترك المايك") || txt.includes("نزول");
      const wave = ensureWaveBar(card, idx);
      const segs = Array.from(wave.querySelectorAll(".azaza-wave-seg"));
      const tag = wave.querySelector(".azaza-wave-status");

      if (activeMic && talking) {
        wave.style.borderColor = "#ffd166";
        wave.style.boxShadow = "0 0 12px rgba(255,209,102,0.5)";
        if (tag) {
          tag.style.color = "#ffd166";
          tag.textContent = "ذبذبة نشطة";
        }
        segs.forEach((seg, i) => {
          const waveShape = Math.abs(Math.sin(t + i * 0.6));
          const h = Math.max(5, Math.min(20, Math.round(5 + waveShape * 15)));
          seg.style.height = h + "px";
          seg.style.background = (i % 2 === 0) ? "#ffd166" : "#74c69d";
        });
      } else if (activeMic) {
        wave.style.borderColor = "#52b788";
        wave.style.boxShadow = "none";
        if (tag) {
          tag.style.color = "#95d5b2";
          tag.textContent = "في الانتظار";
        }
        segs.forEach((seg, i) => {
          seg.style.height = (5 + ((i + Math.floor(t / 4)) % 3) * 2) + "px";
          seg.style.background = "#52b788";
        });
      } else {
        wave.style.borderColor = "#2d6a4f";
        wave.style.boxShadow = "none";
        if (tag) {
          tag.style.color = "#74c69d";
          tag.textContent = "مايك " + (idx + 1);
        }
        segs.forEach((seg) => {
          seg.style.height = "4px";
          seg.style.background = "#2d6a4f";
        });
      }
    });
  }

  document.addEventListener("click", (e) => {
    wakeAudioCtx();
    const label = (e.target && e.target.textContent) || "";
    if (
      label.includes("أخذ المايك") ||
      label.includes("صعود") ||
      label.includes("دخول المايك") ||
      label.includes("دخول الاجتماع") ||
      label.includes("تفعيل صوت الهاتف")
    ) {
      captureMicForWave();
    }
  }, true);

  setInterval(tickSoundWave, 110);
})();
</script>
"""

if marker in content and "window.__azazaSoundWaveFeatureV2" not in content:
    content = content.replace(marker, sound_wave_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_SOUND_WAVE_FEATURE")
else:
    print("CHECK_SOUND_WAVE_MARKER")
