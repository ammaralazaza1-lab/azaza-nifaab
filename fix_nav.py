with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

nav_fix_js = """
<script>
(function() {
  if (window.__azazaNavFix) return;
  window.__azazaNavFix = true;

  function fallbackSwitch(index, btn) {
    const navButtons = Array.from(document.querySelectorAll(".bottom-nav button, .bottom-nav .nav-item, .bottom-nav a"));
    navButtons.forEach(b => b.classList.remove("active"));
    if (btn) btn.classList.add("active");

    const screens = Array.from(document.querySelectorAll("[id^='screen-'], .tab-screen, .page-section, main > section"));
    if (screens.length > index) {
      screens.forEach((s, idx) => {
        s.style.display = (idx === index) ? "block" : "none";
      });
    }
  }

  function bindBottomNav() {
    const nav = document.querySelector(".bottom-nav");
    if (!nav) return;
    const buttons = Array.from(nav.querySelectorAll("button, .nav-item, a, div[onclick]"));
    buttons.forEach((btn, idx) => {
      btn.style.pointerEvents = "auto";
      btn.style.cursor = "pointer";
      btn.addEventListener("click", function(e) {
        if (typeof window.switchTab === "function") {
          try {
            const targetScreen = btn.dataset.screen || btn.dataset.tab || "";
            if (targetScreen) {
              window.switchTab(targetScreen, btn);
              return;
            }
          } catch (err) {}
        }
        fallbackSwitch(idx, btn);
      }, false);
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindBottomNav);
  } else {
    bindBottomNav();
  }
})();
</script>
"""

if marker in content and "window.__azazaNavFix" not in content:
    content = content.replace(marker, nav_fix_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_NAV_FIX")
else:
    print("CHECK_NAV_MARKER")
