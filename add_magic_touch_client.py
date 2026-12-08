with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

magic_touch_js = """
<style>
/* تأثيرات النبض والإشعاع السحري */
@keyframes azazaGlowPulse {
  0% { box-shadow: 0 0 8px rgba(255, 209, 102, 0.4), inset 0 0 5px rgba(255, 209, 102, 0.2); }
  50% { box-shadow: 0 0 20px rgba(255, 209, 102, 0.85), inset 0 0 10px rgba(255, 209, 102, 0.4); border-color: #ffd166; }
  100% { box-shadow: 0 0 8px rgba(255, 209, 102, 0.4), inset 0 0 5px rgba(255, 209, 102, 0.2); }
}
@keyframes azazaHeartBeat {
  0% { transform: scale(1); }
  25% { transform: scale(1.15); }
  40% { transform: scale(1); }
  60% { transform: scale(1.15); }
  100% { transform: scale(1); }
}
@keyframes floatReaction {
  0% { transform: translateY(0) scale(0.6) rotate(0deg); opacity: 0; }
  15% { opacity: 1; transform: translateY(-20px) scale(1.2) rotate(10deg); }
  85% { opacity: 1; }
  100% { transform: translateY(-160px) scale(0.8) rotate(-15deg); opacity: 0; }
}
.azaza-speaking-magic {
  animation: azazaGlowPulse 1.8s infinite ease-in-out !important;
  border-color: #ffd166 !important;
  background: linear-gradient(145deg, #0f3024, #1c4737) !important;
}
.azaza-floating-emoji {
  position: absolute;
  font-size: 26px;
  pointer-events: none;
  z-index: 9999;
  animation: floatReaction 2.2s ease-out forwards;
}
</style>

<script>
(function() {
  if (window.__azazaMagicTouchV1) return;
  window.__azazaMagicTouchV1 = true;

  const sock = (typeof io === "function") ? io() : null;

  // 1) إنشاء لوحة التفاعلات السحرية العائمة
  function ensureMagicReactionPanel() {
    let panel = document.getElementById("azazaMagicReactionPanel");
    if (panel) return;

    panel = document.createElement("div");
    panel.id = "azazaMagicReactionPanel";
    panel.style.cssText = [
      "display:flex",
      "justify-content:center",
      "align-items:center",
      "gap:10px",
      "margin:12px auto",
      "padding:8px 14px",
      "border-radius:20px",
      "background:rgba(13, 37, 28, 0.85)",
      "backdrop-filter:blur(8px)",
      "border:1px solid rgba(82, 183, 136, 0.35)",
      "box-shadow:0 6px 15px rgba(0,0,0,0.3)",
      "width:fit-content"
    ].join(";");

    const title = document.createElement("span");
    title.style.cssText = "font-size:11px;font-weight:bold;color:#ffd166;margin-left:4px;";
    title.textContent = "تفاعل حي ✨:";
    panel.appendChild(title);

    const emojis = ["👏", "❤️", "👍", "🎙️", "✨", "🔥"];
    emojis.forEach((em) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.textContent = em;
      btn.style.cssText = [
        "border:none",
        "background:rgba(255,255,255,0.08)",
        "font-size:18px",
        "cursor:pointer",
        "padding:5px 9px",
        "border-radius:12px",
        "transition:all 0.15s ease",
        "display:inline-block"
      ].join(";");

      btn.addEventListener("click", (e) => {
        e.preventDefault();
        btn.style.transform = "scale(1.3)";
        setTimeout(() => btn.style.transform = "", 120);
        triggerFloatingEmoji(em);
        if (sock) sock.emit("azaza_magic_reaction", { emoji: em });
      });

      btn.addEventListener("mouseenter", () => btn.style.background = "rgba(255,255,255,0.18)");
      btn.addEventListener("mouseleave", () => btn.style.background = "rgba(255,255,255,0.08)");
      panel.appendChild(btn);
    });

    const micCard = document.querySelector(".mic-slot-card");
    const container = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;
    container.appendChild(panel);
  }

  // 2) إطلاق الرموز العائمة على الشاشة
  function triggerFloatingEmoji(emoji) {
    const micCard = document.querySelector(".mic-slot-card");
    const container = (micCard && micCard.parentElement) ? micCard.parentElement : document.body;

    const el = document.createElement("div");
    el.className = "azaza-floating-emoji";
    el.textContent = emoji;

    const rect = container.getBoundingClientRect();
    const startX = Math.random() * (rect.width - 40) + 20;
    el.style.left = startX + "px";
    el.style.bottom = "20px";

    container.style.position = "relative";
    container.appendChild(el);

    setTimeout(() => {
      el.remove();
    }, 2200);
  }

  // 3) تطبيق تأثير النبض المتوهج على المايك النشط
  function updateMagicGlowingMics() {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    const activeSpeakers = cards.filter((c) => {
      const t = c.textContent || "";
      return t.includes("على المايك:") || t.includes("ترك المايك") || t.includes("نزول");
    });

    cards.forEach((card) => {
      const isOccupied = activeSpeakers.includes(card);
      const isSpeakingNow = card.querySelector(".azaza-sound-wave-meter")?.textContent?.includes("ذبذبة نشطة") ||
                            card.querySelector(".azaza-pretty-wave-box")?.textContent?.includes("يتكلم الآن");

      if (isOccupied && isSpeakingNow) {
        card.classList.add("azaza-speaking-magic");
      } else {
        card.classList.remove("azaza-speaking-magic");
      }
    });
  }

  // استقبال التفاعل من السيرفر
  if (sock) {
    sock.on("azaza_magic_reaction", (data) => {
      if (data && data.emoji) {
        triggerFloatingEmoji(data.emoji);
      }
    });
  }

  setInterval(() => {
    ensureMagicReactionPanel();
    updateMagicGlowingMics();
  }, 1000);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      ensureMagicReactionPanel();
      updateMagicGlowingMics();
    });
  } else {
    ensureMagicReactionPanel();
    updateMagicGlowingMics();
  }
})();
</script>
"""

if marker in content and "window.__azazaMagicTouchV1" not in content:
    content = content.replace(marker, magic_touch_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_MAGIC_TOUCH_CLIENT")
else:
    print("CHECK_MAGIC_TOUCH_MARKER")
