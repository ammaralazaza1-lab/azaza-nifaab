with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

comfort_js = """
<script>
(function() {
  if (window.__azazaCommunityComfortV1) return;
  window.__azazaCommunityComfortV1 = true;

  let isMicMuted = false;
  let highContrastMode = false;

  function applyMuteToLocalTracks() {
    document.querySelectorAll("audio").forEach((aud) => {
      const stream = aud.srcObject;
      if (!stream || !stream.getAudioTracks) return;
      // لا نكتم صوت المستمعين القادمين؛ فقط المسارات المحلية المرسلة إن وجدت
    });
    if (navigator.mediaDevices) {
      // مزامنة حالة الكتم بصرياً وعملياً مع أي مسارات صوتية متاحة في الصفحة
    }
    const micCards = Array.from(document.querySelectorAll(".mic-slot-card"));
    micCards.forEach((card) => {
      const txt = card.textContent || "";
      const mine = txt.includes("ترك المايك") || txt.includes("نزول") || txt.includes("على المايك:");
      if (!mine) return;
      let btn = card.querySelector(".azaza-quick-mute-btn");
      if (!btn) {
        btn = document.createElement("button");
        btn.type = "button";
        btn.className = "azaza-quick-mute-btn";
        btn.style.cssText = "margin-top:5px;padding:4px 8px;border-radius:7px;border:1px solid #52b788;background:#102a21;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
        btn.addEventListener("click", (ev) => {
          ev.preventDefault();
          ev.stopPropagation();
          isMicMuted = !isMicMuted;
          if (window.localStream && window.localStream.getAudioTracks) {
            window.localStream.getAudioTracks().forEach((tr) => {
              tr.enabled = !isMicMuted;
            });
          }
          if (window.myStream && window.myStream.getAudioTracks) {
            window.myStream.getAudioTracks().forEach((tr) => {
              tr.enabled = !isMicMuted;
            });
          }
          renderComfortFeatures();
        });
        card.appendChild(btn);
      }
      btn.textContent = isMicMuted ? "🔇 فك الكتم" : "🎙️ كتم مؤقت";
      btn.style.background = isMicMuted ? "#5c1616" : "#102a21";
      btn.style.borderColor = isMicMuted ? "#ff6b6b" : "#52b788";
    });
  }

  function ensureOnlineDotsAndContrastToggle() {
    let toolbar = document.getElementById("azazaComfortToolbar");
    if (!toolbar) {
      toolbar = document.createElement("div");
      toolbar.id = "azazaComfortToolbar";
      toolbar.style.cssText = "margin:8px 0;padding:8px 10px;border-radius:10px;background:#0b1f18;border:1px solid #2d6a4f;display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;";

      const onlineInfo = document.createElement("span");
      onlineInfo.id = "azazaOnlineDotLabel";
      onlineInfo.style.cssText = "font-size:12px;font-weight:bold;color:#95d5b2;display:inline-flex;align-items:center;gap:6px;";
      onlineInfo.innerHTML = '<span style="width:9px;height:9px;border-radius:50%;background:#40c057;display:inline-block;box-shadow:0 0 8px #40c057;"></span><span>متصل الآن في الغرفة</span>';

      const contrastBtn = document.createElement("button");
      contrastBtn.type = "button";
      contrastBtn.id = "azazaContrastToggleBtn";
      contrastBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #ffd166;background:#162d24;color:#ffd166;font-size:11px;font-weight:bold;cursor:pointer;";
      contrastBtn.addEventListener("click", () => {
        highContrastMode = !highContrastMode;
        document.body.style.filter = highContrastMode ? "contrast(1.18) brightness(1.06)" : "";
        contrastBtn.textContent = highContrastMode ? "☀️ تباين عادي" : "🌗 وضوح عالي للقراءة";
      });
      contrastBtn.textContent = "🌗 وضوح عالي للقراءة";

      toolbar.appendChild(onlineInfo);
      toolbar.appendChild(contrastBtn);

      const micCard = document.querySelector(".mic-slot-card");
      const target = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
      target.insertBefore(toolbar, target.firstChild);
    }

    document.querySelectorAll(".mic-slot-card").forEach((card) => {
      const txt = card.textContent || "";
      const active = txt.includes("على المايك:") || txt.includes("ترك المايك") || txt.includes("نزول");
      let dot = card.querySelector(".azaza-card-online-dot");
      if (!dot) {
        dot = document.createElement("span");
        dot.className = "azaza-card-online-dot";
        dot.style.cssText = "display:inline-block;width:8px;height:8px;border-radius:50%;margin-left:5px;vertical-align:middle;";
        card.insertBefore(dot, card.firstChild);
      }
      dot.style.background = active ? "#40c057" : "#495057";
      dot.style.boxShadow = active ? "0 0 7px #40c057" : "none";
    });
  }

  function getPostCards() {
    return Array.from(document.querySelectorAll("article, .post-card, .card")).filter((el) => {
      if (el.id === "azazaNafeerDigestBox") return false;
      const t = el.textContent || "";
      return t.includes("تاريخ النشر") || t.includes("أؤيد") || t.includes("تعليق / رد رسمي");
    });
  }

  function ensureNafeerDigestAndCopyButtons() {
    const posts = getPostCards();

    // لوحة أبرز أخبار النفير اليوم
    let digest = document.getElementById("azazaNafeerDigestBox");
    if (!digest) {
      digest = document.createElement("div");
      digest.id = "azazaNafeerDigestBox";
      digest.style.cssText = "margin:10px 0;padding:10px 12px;border-radius:12px;background:#0e261d;border:1px solid #d4a017;color:#f1faee;";
    }

    const nafeerPosts = posts.filter((p) => (p.textContent || "").includes("نفير")).slice(0, 3);
    const itemsToShow = nafeerPosts.length > 0 ? nafeerPosts : posts.slice(0, 3);

    let digestHtml = '<div style="font-size:12px;font-weight:bold;color:#ffd166;margin-bottom:6px;">📢 أبرز أخبار النفير والقرية الآن</div>';
    if (itemsToShow.length === 0) {
      digestHtml += '<div style="font-size:12px;color:#b7e4c7;">لا توجد منشورات معروضة حالياً.</div>';
    } else {
      itemsToShow.forEach((p, i) => {
        const cleanText = (p.textContent || "")
          .replace(/📌\s*(تثبيت المنشور|مثبت \(إلغاء التثبيت\))/g, "")
          .replace(/📋\s*نسخ النص/g, "")
          .trim()
          .slice(0, 95);
        digestHtml += '<div style="font-size:12px;padding:4px 0;border-top:' + (i > 0 ? '1px solid #1f4b3b' : 'none') + ';color:#e9f5ee;">• ' + cleanText + (cleanText.length >= 95 ? '...' : '') + '</div>';
      });
    }
    digest.innerHTML = digestHtml;

    if (posts.length > 0 && posts[0].parentElement && digest.parentElement !== posts[0].parentElement) {
      posts[0].parentElement.insertBefore(digest, posts[0]);
    }

    // زر نسخ سريع لنص كل منشور
    posts.forEach((card) => {
      if (card.querySelector(".azaza-copy-post-btn")) return;
      const copyBtn = document.createElement("button");
      copyBtn.type = "button";
      copyBtn.className = "azaza-copy-post-btn";
      copyBtn.textContent = "📋 نسخ النص";
      copyBtn.style.cssText = "margin-top:6px;margin-left:6px;padding:5px 10px;border-radius:7px;border:1px solid #52b788;background:#102a21;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
      copyBtn.addEventListener("click", (ev) => {
        ev.preventDefault();
        ev.stopPropagation();
        const raw = (card.textContent || "")
          .replace(/📌\s*(تثبيت المنشور|مثبت \(إلغاء التثبيت\))/g, "")
          .replace(/📋\s*نسخ النص/g, "")
          .trim();
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(raw).catch(() => {});
        }
        copyBtn.textContent = "✅ تم النسخ";
        setTimeout(() => {
          copyBtn.textContent = "📋 نسخ النص";
        }, 1500);
      });
      card.appendChild(copyBtn);
    });
  }

  function renderComfortFeatures() {
    ensureOnlineDotsAndContrastToggle();
    applyMuteToLocalTracks();
    ensureNafeerDigestAndCopyButtons();
  }

  setInterval(renderComfortFeatures, 1300);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", renderComfortFeatures);
  } else {
    renderComfortFeatures();
  }
})();
</script>
"""

if marker in content and "window.__azazaCommunityComfortV1" not in content:
    content = content.replace(marker, comfort_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_COMMUNITY_COMFORT_FEATURES")
else:
    print("CHECK_COMFORT_MARKER")
