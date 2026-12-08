with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

layout_fix_js = """
<script>
(function() {
  if (window.__azazaAllMicsVisibleLayoutV1) return;
  window.__azazaAllMicsVisibleLayoutV1 = true;

  function applyVisibleMicsLayout() {
    const cards = Array.from(document.querySelectorAll(".mic-slot-card"));
    if (cards.length === 0) return;

    const parent = cards[0].parentElement;
    if (parent) {
      parent.style.display = "grid";
      parent.style.gridTemplateColumns = window.innerWidth < 520 ? "repeat(2, minmax(0, 1fr))" : "repeat(3, minmax(0, 1fr))";
      parent.style.gap = "8px";
      parent.style.width = "100%";
      parent.style.maxWidth = "100%";
      parent.style.overflowX = "hidden";
      parent.style.boxSizing = "border-box";
    }

    cards.forEach((card, idx) => {
      card.style.width = "100%";
      card.style.maxWidth = "100%";
      card.style.minWidth = "0";
      card.style.boxSizing = "border-box";
      card.style.overflow = "hidden";
      card.style.display = "flex";
      card.style.flexDirection = "column";
      card.style.justifyContent = "space-between";
      card.style.alignItems = "stretch";
      card.style.gap = "6px";
      card.style.padding = "10px";
      card.style.borderRadius = "12px";

      if (idx === 0 && cards.length >= 5) {
        card.style.gridColumn = "1 / -1";
      } else {
        card.style.gridColumn = "";
      }

      card.querySelectorAll("button").forEach((btn) => {
        btn.style.maxWidth = "100%";
        btn.style.whiteSpace = "nowrap";
        btn.style.fontSize = "11px";
        btn.style.padding = "6px 8px";
        btn.style.boxSizing = "border-box";
      });

      card.querySelectorAll(".azaza-sound-wave-meter, .azaza-pretty-wave-box").forEach((waveBox) => {
        waveBox.style.width = "100%";
        waveBox.style.maxWidth = "100%";
        waveBox.style.boxSizing = "border-box";
        waveBox.style.flexWrap = "wrap";
        waveBox.style.justifyContent = "center";
        waveBox.style.height = "auto";
        waveBox.style.minHeight = "26px";
      });
    });
  }

  setInterval(applyVisibleMicsLayout, 600);
  window.addEventListener("resize", applyVisibleMicsLayout);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", applyVisibleMicsLayout);
  } else {
    applyVisibleMicsLayout();
  }
})();
</script>
"""

if marker in content and "window.__azazaAllMicsVisibleLayoutV1" not in content:
    content = content.replace(marker, layout_fix_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_ALL_MICS_VISIBLE_LAYOUT")
else:
    print("CHECK_MICS_LAYOUT_MARKER")
