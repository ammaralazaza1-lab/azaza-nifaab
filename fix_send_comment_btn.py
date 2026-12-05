with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

send_comment_js = """
<script>
(function() {
  if (window.__azazaSendCommentFix) return;
  window.__azazaSendCommentFix = true;

  function getCommentAuthor() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();
  }

  function extractPostId(card) {
    let el = card;
    for (let i = 0; i < 4 && el; i++) {
      const pid = el.getAttribute("data-post-id") || el.getAttribute("data-id") || el.id || "";
      if (pid && !pid.startsWith("azaza")) {
        return pid.replace(/^post[-_]/i, "");
      }
      const hidden = el.querySelector("input[name='postId'], input[name='id']");
      if (hidden && hidden.value) return hidden.value;
      el = el.parentElement;
    }
    return "";
  }

  function renderCommentItem(container, author, text) {
    let list = container.querySelector(".azaza-live-comments-rendered");
    if (!list) {
      list = document.createElement("div");
      list.className = "azaza-live-comments-rendered";
      list.style.cssText = "margin-top:8px;display:flex;flex-direction:column;gap:6px;";
      container.appendChild(list);
    }
    const row = document.createElement("div");
    row.style.cssText = "padding:7px 10px;border-radius:8px;background:#143629;border-right:3px solid #ffd166;color:#f1faee;font-size:12px;";
    row.innerHTML = `<strong style="color:#ffd166;">${author}:</strong> <span>${text}</span>`;
    list.appendChild(row);
  }

  function bindAllSendCommentButtons() {
    const allBtns = Array.from(document.querySelectorAll("button, input[type='submit']"));
    allBtns.forEach((btn) => {
      if (btn.dataset.azazaSendBound) return;
      const txt = (btn.textContent || btn.value || "").trim();
      if (txt !== "إرسال" && !txt.includes("إرسال تعليق")) return;

      const card = btn.closest("article, .post-card, .card, section, div") || btn.parentElement;
      if (!card) return;
      const hasCommentContext =
        (card.textContent || "").includes("تعليق") ||
        (card.textContent || "").includes("أؤيد") ||
        (card.textContent || "").includes("تاريخ النشر");
      if (!hasCommentContext) return;

      btn.dataset.azazaSendBound = "1";
      btn.style.pointerEvents = "auto";
      btn.style.cursor = "pointer";

      btn.addEventListener("click", async function(ev) {
        const inp = card.querySelector("input[type='text'], input:not([type]), textarea");
        const commentText = (inp && inp.value ? inp.value : "").trim();
        if (!commentText) {
          if (inp) inp.focus();
          return;
        }

        ev.preventDefault();
        ev.stopPropagation();

        const author = getCommentAuthor();
        const postId = extractPostId(card);

        renderCommentItem(card, author, commentText);
        if (inp) inp.value = "";

        const sock = typeof io === "function" ? io() : null;
        if (sock) {
          sock.emit("add_comment", { postId, author, text: commentText, comment: commentText });
        }

        const endpoints = ["/add-comment", "/api/comments", "/api/comment"];
        for (const ep of endpoints) {
          try {
            const r = await fetch(ep, {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({ postId, id: postId, author, comment: commentText, text: commentText })
            });
            if (r.ok) break;
          } catch (e) {}
        }
      }, true);
    });
  }

  setInterval(bindAllSendCommentButtons, 800);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindAllSendCommentButtons);
  } else {
    bindAllSendCommentButtons();
  }
})();
</script>
"""

if marker in content and "window.__azazaSendCommentFix" not in content:
    content = content.replace(marker, send_comment_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_SEND_COMMENT_BTN_FIX")
else:
    print("CHECK_SEND_COMMENT_MARKER")
