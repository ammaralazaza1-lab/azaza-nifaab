with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

publish_js = """
<script>
(function() {
  if (window.__azazaPublishFix) return;
  window.__azazaPublishFix = true;

  function findPublishSection() {
    const headings = Array.from(document.querySelectorAll("h1, h2, h3, h4, div, section, form"));
    const sec = headings.find(el => (el.textContent || "").includes("2. إنشاء منشور جديد"));
    const root = sec ? (sec.closest("section, form, div") || sec) : document.body;
    const btn = Array.from(root.querySelectorAll("button, input[type='submit']")).find(b => {
      const t = (b.textContent || b.value || "").trim();
      return t.includes("نشر") || t.includes("إرسال") || t.includes("إضافة");
    });
    return { root, btn };
  }

  function showPublishStatus(root, msg, ok) {
    let badge = document.getElementById("azazaPublishStatusMsg");
    if (!badge) {
      badge = document.createElement("div");
      badge.id = "azazaPublishStatusMsg";
      badge.style.cssText = "margin-top:8px;padding:8px 10px;border-radius:8px;font-size:12px;font-weight:bold;";
      root.appendChild(badge);
    }
    badge.textContent = msg;
    badge.style.background = ok ? "#1b4332" : "#590d22";
    badge.style.color = ok ? "#d8f3dc" : "#ffb3c1";
    badge.style.border = ok ? "1px solid #52b788" : "1px solid #ff758f";
  }

  async function handlePublish(root, btn, ev) {
    if (ev) {
      ev.preventDefault();
      ev.stopPropagation();
    }

    const selectEl = root.querySelector("select");
    const inputs = Array.from(root.querySelectorAll("input[type='text'], input:not([type])"));
    const titleInput = inputs.find(i => (i.placeholder || "").includes("عنوان")) || inputs[0];
    const textarea = root.querySelector("textarea");

    const category = (selectEl && selectEl.value ? selectEl.value : "جديد القرية").trim();
    const title = (titleInput && titleInput.value ? titleInput.value : "").trim();
    const details = (textarea && textarea.value ? textarea.value : "").trim();
    const author = (
      localStorage.getItem("azazaUserName") ||
      localStorage.getItem("userName") ||
      window.currentUser ||
      "عضو القرية"
    ).trim();

    if (!title && !details) {
      showPublishStatus(root, "⚠️ اكتب عنوان المنشور أو التفاصيل أولاً قبل النشر.", false);
      return;
    }

    const payload = {
      author,
      category,
      title: title || category,
      content: details || title,
      nafeerNeed: category.includes("نفير") ? (title || details) : ""
    };

    try {
      const res = await fetch("/add-post", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload)
      });

      if (res.ok) {
        if (titleInput) titleInput.value = "";
        if (textarea) textarea.value = "";
        showPublishStatus(root, "✅ تم نشر المنشور بنجاح وسيظهر في الرئيسية.", true);
        const pubSock = typeof io === "function" ? io() : null;
        if (pubSock) pubSock.emit("new_post", payload);
        return;
      }
    } catch (e) {}

    const form = root.querySelector("form") || btn.closest("form");
    if (form) {
      form.submit();
      return;
    }

    showPublishStatus(root, "⚠️ تعذر إرسال المنشور، تأكد من الاتصال بالسيرفر وحاول مرة أخرى.", false);
  }

  function bindPublishButton() {
    const { root, btn } = findPublishSection();
    if (!btn || btn.dataset.azazaPublishBound) return;
    btn.dataset.azazaPublishBound = "1";
    btn.style.pointerEvents = "auto";
    btn.style.cursor = "pointer";
    btn.addEventListener("click", (ev) => handlePublish(root, btn, ev), true);

    const form = root.querySelector("form") || btn.closest("form");
    if (form && !form.dataset.azazaPublishFormBound) {
      form.dataset.azazaPublishFormBound = "1";
      form.addEventListener("submit", (ev) => handlePublish(root, btn, ev), true);
    }
  }

  setInterval(bindPublishButton, 1000);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindPublishButton);
  } else {
    bindPublishButton();
  }
})();
</script>
"""

if marker in content and "window.__azazaPublishFix" not in content:
    content = content.replace(marker, publish_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_PUBLISH_BTN_FIX")
else:
    print("CHECK_PUBLISH_MARKER")
