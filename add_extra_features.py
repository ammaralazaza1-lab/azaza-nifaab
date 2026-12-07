with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

extra_features_js = """
<script>
(function() {
  if (window.__azazaExtraFeaturesV1) return;
  window.__azazaExtraFeaturesV1 = true;

  // 1) مؤشر حالة الغرفة والحضور المباشر
  function ensureRoomStatusBanner() {
    let banner = document.getElementById("azazaRoomStatusBanner");
    if (!banner) {
      banner = document.createElement("div");
      banner.id = "azazaRoomStatusBanner";
      banner.style.cssText = "margin:8px 0;padding:8px 12px;border-radius:10px;background:#0d251c;border:1px solid #2d6a4f;color:#d8f3dc;font-size:12px;font-weight:bold;display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;";
      const micCard = document.querySelector(".mic-slot-card");
      const targetParent = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
      targetParent.insertBefore(banner, targetParent.firstChild);
    }

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const activeSpeakers = cards.filter((c) => {
      const t = c.textContent || "";
      return t.includes("على المايك:") || t.includes("ترك المايك") || t.includes("نزول");
    }).length;

    const statusText = activeSpeakers > 0
      ? ("🟢 الغرفة نشطة الآن (" + activeSpeakers + " متحدث)")
      : "🟡 الغرفة متاحة — بانتظار بدء الحديث";

    const countBadge = document.getElementById("azazaLiveListenersCountBadge");
    const countLabel = countBadge ? countBadge.textContent : "👥 الحضور: 1";

    banner.innerHTML = `<span>${statusText}</span><span style="color:#ffd166;">${countLabel}</span>`;
  }

  // 2) تنبيه المتحدث النشط وإشارة الذبذبة الحية
  const audioAnalysers = new Map();

  function monitorAudioStreamsForWaveform() {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return;

    document.querySelectorAll("audio").forEach((aud, idx) => {
      if (!aud.srcObject || audioAnalysers.has(aud)) return;
      try {
        const ctx = new AudioCtx();
        if (ctx.state === "suspended") ctx.resume().catch(() => {});
        const src = ctx.createMediaStreamSource(aud.srcObject);
        const analyser = ctx.createAnalyser();
        analyser.fftSize = 256;
        src.connect(analyser);
        const dataArr = new Uint8Array(analyser.frequencyBinCount);
        audioAnalysers.set(aud, { analyser, dataArr, idx });
      } catch (e) {}
    });

    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    let anySpeaking = false;

    audioAnalysers.forEach((entry) => {
      entry.analyser.getByteFrequencyData(entry.dataArr);
      let sum = 0;
      for (let i = 0; i < entry.dataArr.length; i++) sum += entry.dataArr[i];
      const avg = sum / entry.dataArr.length;
      if (avg > 14) anySpeaking = true;
    });

    cards.forEach((card, i) => {
      const txt = card.textContent || "";
      const isOccupied = txt.includes("على المايك:") || txt.includes("ترك المايك") || txt.includes("نزول");
      let waveEl = card.querySelector(".azaza-live-wave-pill");
      if (!waveEl) {
        waveEl = document.createElement("div");
        waveEl.className = "azaza-live-wave-pill";
        waveEl.style.cssText = "margin-top:4px;padding:3px 7px;border-radius:999px;font-size:10px;font-weight:bold;text-align:center;transition:all 0.2s ease;";
        card.appendChild(waveEl);
      }

      if (isOccupied && anySpeaking) {
        card.style.boxShadow = "0 0 14px rgba(255, 209, 102, 0.75)";
        card.style.borderColor = "#ffd166";
        waveEl.style.background = "#ffd166";
        waveEl.style.color = "#111";
        waveEl.textContent = "〰️ يتحدث الآن...";
      } else if (isOccupied) {
        card.style.boxShadow = "0 0 8px rgba(82, 183, 136, 0.45)";
        card.style.borderColor = "#52b788";
        waveEl.style.background = "#1b4332";
        waveEl.style.color = "#d8f3dc";
        waveEl.textContent = "🎙️ ميكروفون مفعل";
      } else {
        card.style.boxShadow = "";
        card.style.borderColor = "";
        waveEl.style.background = "transparent";
        waveEl.style.color = "#95d5b2";
        waveEl.textContent = "";
      }
    });
  }

  // 3) تثبيت منشورات النفير والأخبار المهمة في أعلى القائمة
  const PIN_STORAGE_KEY = "azaza_pinned_posts_v1";

  function getPinnedIds() {
    try {
      return JSON.parse(localStorage.getItem(PIN_STORAGE_KEY) || "[]");
    } catch (e) {
      return [];
    }
  }

  function savePinnedIds(list) {
    try {
      localStorage.setItem(PIN_STORAGE_KEY, JSON.stringify(list));
    } catch (e) {}
  }

  function getCardPinKey(card, idx) {
    const raw = (card.textContent || "").trim().slice(0, 40).replace(/\s+/g, "_");
    return raw || ("pinned_card_" + idx);
  }

  function applyPinnedOrderAndButtons() {
    const pinnedSet = new Set(getPinnedIds());
    const cards = Array.from(document.querySelectorAll("article, .post-card, .card")).filter((el) => {
      const t = el.textContent || "";
      return t.includes("تاريخ النشر") || t.includes("أؤيد") || t.includes("تعليق / رد رسمي");
    });

    cards.forEach((card, idx) => {
      const key = getCardPinKey(card, idx);
      const isPinned = pinnedSet.has(key);

      let pinBtn = card.querySelector(".azaza-pin-post-btn");
      if (!pinBtn) {
        pinBtn = document.createElement("button");
        pinBtn.type = "button";
        pinBtn.className = "azaza-pin-post-btn";
        pinBtn.style.cssText = "margin-top:6px;margin-left:6px;padding:5px 10px;border-radius:7px;border:1px solid #d4a017;background:#1a2e25;color:#ffd166;font-size:11px;font-weight:bold;cursor:pointer;";
        pinBtn.addEventListener("click", (ev) => {
          ev.preventDefault();
          ev.stopPropagation();
          const cur = new Set(getPinnedIds());
          if (cur.has(key)) {
            cur.delete(key);
          } else {
            cur.add(key);
          }
          savePinnedIds(Array.from(cur));
          applyPinnedOrderAndButtons();
        });
        card.appendChild(pinBtn);
      }

      pinBtn.textContent = isPinned ? "📌 مثبت (إلغاء التثبيت)" : "📌 تثبيت المنشور";
      card.style.border = isPinned ? "2px solid #ffd166" : "";

      if (isPinned && card.parentElement) {
        card.parentElement.insertBefore(card, card.parentElement.firstChild);
      }
    });
  }

  setInterval(() => {
    ensureRoomStatusBanner();
    monitorAudioStreamsForWaveform();
    applyPinnedOrderAndButtons();
  }, 1000);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      ensureRoomStatusBanner();
      monitorAudioStreamsForWaveform();
      applyPinnedOrderAndButtons();
    });
  } else {
    ensureRoomStatusBanner();
    monitorAudioStreamsForWaveform();
    applyPinnedOrderAndButtons();
  }
})();
</script>
"""

if marker in content and "window.__azazaExtraFeaturesV1" not in content:
    content = content.replace(marker, extra_features_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_EXTRA_FEATURES")
else:
    print("CHECK_EXTRA_MARKER")
