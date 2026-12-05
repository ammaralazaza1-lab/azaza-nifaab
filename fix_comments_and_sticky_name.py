with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

comments_name_js = """
<script>
(function() {
  if (window.__azazaCommentsStickyName) return;
  window.__azazaCommentsStickyName = true;

  function getSavedName() {
    return (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      ""
    ).trim();
  }

  function getSavedRegion() {
    return (localStorage.getItem("azazaRegion") || "داخل العزازة النفيعاب").trim();
  }

  function applyStickyIdentity() {
    const savedName = getSavedName();
    const savedRegion = getSavedRegion();
    if (!savedName) return;

    window.currentUser = savedName;
    if (!localStorage.getItem("azazaUserName")) localStorage.setItem("azazaUserName", savedName);
    if (!localStorage.getItem("userName")) localStorage.setItem("userName", savedName);

    const verifyBtn = Array.from(document.querySelectorAll("button, input[type='submit'], a")).find(
      b => ((b.textContent || b.value || "").includes("حفظ وتوثيق اسمي"))
    );
    if (verifyBtn) {
      let box = verifyBtn.closest("section, form, div") || document.body;
      for (let i = 0; i < 4 && box && box.parentElement; i++) {
        if (box.querySelector("input[type='text'], input:not([type]), select") && (box.textContent || "").includes("توثيق الهوية")) break;
        box = box.parentElement;
      }
      const nameInput = box.querySelector("input[type='text'], input:not([type])");
      const regionSelect = box.querySelector("select");
      if (nameInput && !nameInput.value.trim()) {
        nameInput.value = savedName;
      }
      if (regionSelect && savedRegion) {
        const opt = Array.from(regionSelect.options).find(o => o.value === savedRegion || o.text === savedRegion);
        if (opt) regionSelect.value = opt.value;
      }
      let badge = document.getElementById("azazaStickyIdentityBadge");
      if (!badge) {
        badge = document.createElement("div");
        badge.id = "azazaStickyIdentityBadge";
        badge.style.cssText = "margin-bottom:8px;padding:6px 10px;border-radius:8px;background:#1b4332;border:1px solid #52b788;color:#d8f3dc;font-size:12px;font-weight:bold;";
        box.insertBefore(badge, box.firstChild);
      }
      badge.textContent = "👤 الاسم الثابت المسجل: " + savedName + " (" + savedRegion + ")";
    }
  }

  function ensureCommentBox(card, idx) {
    let box = card.querySelector(".azaza-comment-box");
    if (!box) {
      box = document.createElement("div");
      box.className = "azaza-comment-box";
      box.style.cssText = "margin-top:10px;padding:10px;border-radius:10px;background:#0d221b;border:1px solid #2d6a4f;";
      box.innerHTML = `
        <div class="azaza-comments-list" style="display:flex;flex-direction:column;gap:6px;margin-bottom:8px;font-size:12px;color:#e9f5ee;"></div>
        <div style="display:flex;gap:6px;align-items:center;">
          <input type="text" class="azaza-comment-input" placeholder="اكتب تعليقك أو ردك هنا..." style="flex:1;padding:7px 10px;border-radius:8px;border:1px solid #40916c;background:#081611;color:#fff;font-size:12px;" />
          <button type="button" class="azaza-comment-send" style="padding:7px 12px;border-radius:8px;border:none;background:#d4a017;color:#111;font-weight:bold;cursor:pointer;font-size:12px;">إرسال</button>
        </div>
      `;
      card.appendChild(box);

      const input = box.querySelector(".azaza-comment-input");
      const sendBtn = box.querySelector(".azaza-comment-send");
      const list = box.querySelector(".azaza-comments-list");

      const postIdAttr = card.getAttribute("data-post-id") || card.getAttribute("data-id") || ("post_" + (idx + 1));

      async function submitComment() {
        const text = (input.value || "").trim();
        if (!text) {
          input.focus();
          return;
        }
        const author = getSavedName() || "عضو القرية";
        const item = document.createElement("div");
        item.style.cssText = "padding:6px 8px;border-radius:7px;background:#143629;border-right:3px solid #ffd166;";
        item.innerHTML = `<strong style="color:#ffd166;">${author}:</strong> <span>${text}</span>`;
        list.appendChild(item);
        input.value = "";

        const cSock = typeof io === "function" ? io() : null;
        if (cSock) {
          cSock.emit("add_comment", { postId: postIdAttr, author, text });
        }
        try {
          await fetch("/add-comment", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ postId: postIdAttr, author, comment: text, text })
          });
        } catch (e) {}
      }

      sendBtn.addEventListener("click", (ev) => {
        ev.preventDefault();
        ev.stopPropagation();
        submitComment();
      });
      input.addEventListener("keydown", (ev) => {
        if (ev.key === "Enter") {
          ev.preventDefault();
          submitComment();
        }
      });
    }
    return box;
  }

  function bindCommentButtons() {
    const buttons = Array.from(document.querySelectorAll("button, a")).filter(b =>
      ((b.textContent || "").includes("تعليق / رد رسمي") || (b.textContent || "").trim() === "تعليق")
    );

    buttons.forEach((btn, idx) => {
      if (btn.dataset.azazaCommentBound) return;
      btn.dataset.azazaCommentBound = "1";
      btn.style.pointerEvents = "auto";
      btn.style.cursor = "pointer";

      const card = btn.closest("article, .post-card, .card, section, div") || btn.parentElement;
      btn.addEventListener("click", (ev) => {
        ev.preventDefault();
        ev.stopPropagation();
        const box = ensureCommentBox(card, idx);
        const isHidden = box.style.display === "none";
        box.style.display = isHidden ? "block" : "block";
        const inp = box.querySelector(".azaza-comment-input");
        if (inp) inp.focus();
      }, true);
    });
  }

  setInterval(() => {
    applyStickyIdentity();
    bindCommentButtons();
  }, 1100);

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => {
      applyStickyIdentity();
      bindCommentButtons();
    });
  } else {
    applyStickyIdentity();
    bindCommentButtons();
  }
})();
</script>
"""

if marker in content and "window.__azazaCommentsStickyName" not in content:
    content = content.replace(marker, comments_name_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_COMMENTS_AND_STICKY_NAME")
else:
    print("CHECK_COMMENTS_MARKER")
