with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

home_touches_js = """
<script>
(function() {
  if (window.__azazaHomePageTouchesV1) return;
  window.__azazaHomePageTouchesV1 = true;

  function getReaderName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "أهل العزازة"
    ).trim();
  }

  function isLikelyHomePage() {
    return Boolean(document.querySelector("article, .post-card, .card")) || !document.querySelector(".mic-slot-card");
  }

  function ensureHomeWelcomeBanner() {
    if (document.getElementById("azazaHomeWelcomeBanner")) return;
    if (!isLikelyHomePage()) return;

    const banner = document.createElement("div");
    banner.id = "azazaHomeWelcomeBanner";
    banner.style.cssText = [
      "margin:10px 0",
      "padding:12px 14px",
      "border-radius:14px",
      "background:linear-gradient(135deg,#0d281e,#174232)",
      "border:1px solid #ffd166",
      "box-shadow:0 6px 18px rgba(0,0,0,0.28)",
      "color:#f1faee",
      "display:flex",
      "flex-direction:column",
      "gap:8px"
    ].join(";");

    const topRow = document.createElement("div");
    topRow.style.cssText = "display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;";

    const greetTitle = document.createElement("div");
    greetTitle.style.cssText = "font-size:13px;font-weight:bold;color:#ffd166;";
    greetTitle.textContent = "🌿 مرحباً بك في نبض العزازة النفيعاب (" + getReaderName() + ")";

    const subText = document.createElement("div");
    subText.style.cssText = "font-size:11px;color:#b7e4c7;";
    subText.textContent = "منصة تجمع أهل القرية والمغتربين على الخير والنفير والمتابعة المستمرة";

    topRow.appendChild(greetTitle);
    banner.appendChild(topRow);
    banner.appendChild(subText);

    const quickNav = document.createElement("div");
    quickNav.style.cssText = "display:flex;gap:6px;flex-wrap:wrap;margin-top:2px;";

    const jumpTopBtn = document.createElement("button");
    jumpTopBtn.type = "button";
    jumpTopBtn.textContent = "⬆️ بداية الصفحة";
    jumpTopBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #52b788;background:#0e241b;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
    jumpTopBtn.addEventListener("click", () => window.scrollTo({ top: 0, behavior: "smooth" }));

    const jumpNafeerBtn = document.createElement("button");
    jumpNafeerBtn.type = "button";
    jumpNafeerBtn.textContent = "📢 أخبار النفير";
    jumpNafeerBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #ffd166;background:#1a3a2e;color:#ffd166;font-size:11px;font-weight:bold;cursor:pointer;";
    jumpNafeerBtn.addEventListener("click", () => {
      const digest = document.getElementById("azazaNafeerDigestBox");
      if (digest) {
        digest.scrollIntoView({ behavior: "smooth", block: "center" });
      } else {
        window.scrollTo({ top: 0, behavior: "smooth" });
      }
    });

    const jumpBottomBtn = document.createElement("button");
    jumpBottomBtn.type = "button";
    jumpBottomBtn.textContent = "⬇️ أحدث المنشورات";
    jumpBottomBtn.style.cssText = "padding:5px 10px;border-radius:8px;border:1px solid #52b788;background:#0e241b;color:#d8f3dc;font-size:11px;font-weight:bold;cursor:pointer;";
    jumpBottomBtn.addEventListener("click", () => window.scrollTo({ top: document.body.scrollHeight, behavior: "smooth" }));

    quickNav.appendChild(jumpTopBtn);
    quickNav.appendChild(jumpNafeerBtn);
    quickNav.appendChild(jumpBottomBtn);
    banner.appendChild(quickNav);

    const firstPost = document.querySelector("article, .post-card, .card");
    if (firstPost && firstPost.parentElement) {
      firstPost.parentElement.insertBefore(banner, firstPost);
    } else {
      document.body.insertBefore(banner, document.body.firstChild);
    }
  }

  setInterval(ensureHomeWelcomeBanner, 1200);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", ensureHomeWelcomeBanner);
  } else {
    ensureHomeWelcomeBanner();
  }
})();
</script>
"""

if marker in content and "window.__azazaHomePageTouchesV1" not in content:
    content = content.replace(marker, home_touches_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_HOME_PAGE_TOUCHES")
else:
    print("CHECK_HOME_TOUCHES_MARKER")
