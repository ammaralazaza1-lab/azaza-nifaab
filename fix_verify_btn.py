with open("update.sh", "r", encoding="utf-8", errors="ignore") as f:
    content = f.read()

marker = "</script>\n</body>\n</html>\nINNER_EOF"
if marker not in content:
    marker = "</script>\r\n</body>\r\n</html>\r\nINNER_EOF"

verify_js = """
<script>
(function() {
  if (window.__azazaVerifyFix) return;
  window.__azazaVerifyFix = true;

  function findVerifyButton() {
    const btns = Array.from(document.querySelectorAll("button, input[type='submit'], a"));
    return btns.find(b => ((b.textContent || b.value || "").includes("حفظ وتوثيق اسمي")));
  }

  function getInputsNearVerify(btn) {
    let container = btn.closest("section, form, div") || document.body;
    for (let i = 0; i < 4 && container && container.parentElement; i++) {
      const hasInput = container.querySelector("input[type='text'], input:not([type]), select");
      if (hasInput && (container.textContent || "").includes("توثيق الهوية")) break;
      container = container.parentElement;
    }
    const textInputs = Array.from(container.querySelectorAll("input[type='text'], input:not([type])"));
    const selects = Array.from(container.querySelectorAll("select"));
    return { container, textInputs, selects };
  }

  function showVerifyStatus(container, msg, ok) {
    let badge = document.getElementById("azazaVerifyStatusMsg");
    if (!badge) {
      badge = document.createElement("div");
      badge.id = "azazaVerifyStatusMsg";
      badge.style.cssText = "margin-top:8px;padding:8px 10px;border-radius:8px;font-size:12px;font-weight:bold;";
      container.appendChild(badge);
    }
    badge.textContent = msg;
    badge.style.background = ok ? "#1b4332" : "#590d22";
    badge.style.color = ok ? "#d8f3dc" : "#ffb3c1";
    badge.style.border = ok ? "1px solid #52b788" : "1px solid #ff758f";
  }

  async function handleVerifySubmit(btn, ev) {
    if (ev) {
      ev.preventDefault();
      ev.stopPropagation();
    }
    const { container, textInputs, selects } = getInputsNearVerify(btn);
    const nameInput = textInputs[0];
    const placeSelect = selects[0];
    const userName = (nameInput && nameInput.value ? nameInput.value : "").trim();
    const region = (placeSelect && placeSelect.value ? placeSelect.value : "داخل العزازة النفيعاب").trim();

    if (!userName) {
      showVerifyStatus(container, "⚠️ اكتب اسمك أولاً قبل الضغط على حفظ وتوثيق اسمي.", false);
      if (nameInput) nameInput.focus();
      return;
    }

    localStorage.setItem("azazaUserName", userName);
    localStorage.setItem("userName", userName);
    localStorage.setItem("azazaRegion", region);
    localStorage.setItem("azazaVerified", "1");
    window.currentUser = userName;

    const verifySock = typeof io === "function" ? io() : null;
    if (verifySock) {
      verifySock.emit("verify_user", { userName, region });
    }

    try {
      await fetch("/api/verify", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ userName, region })
      });
    } catch (e) {}

    showVerifyStatus(container, "✅ تم توثيق الاسم: " + userName + " (" + region + ")", true);
    btn.textContent = "تم التوثيق ✓ (" + userName + ")";
    setTimeout(() => {
      if (btn) btn.textContent = "حفظ وتوثيق اسمي";
    }, 3000);
  }

  function bindVerifyButton() {
    const btn = findVerifyButton();
    if (!btn || btn.dataset.azazaVerifyBound) return;
    btn.dataset.azazaVerifyBound = "1";
    btn.style.pointerEvents = "auto";
    btn.style.cursor = "pointer";

    const savedName = localStorage.getItem("azazaUserName") || localStorage.getItem("userName");
    const savedRegion = localStorage.getItem("azazaRegion");
    if (savedName) {
      const { textInputs, selects } = getInputsNearVerify(btn);
      if (textInputs[0] && !textInputs[0].value) textInputs[0].value = savedName;
      if (selects[0] && savedRegion) {
        const opt = Array.from(selects[0].options).find(o => o.value === savedRegion || o.text === savedRegion);
        if (opt) selects[0].value = opt.value;
      }
      window.currentUser = savedName;
    }

    btn.addEventListener("click", (ev) => handleVerifySubmit(btn, ev), true);
  }

  setInterval(bindVerifyButton, 1000);
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", bindVerifyButton);
  } else {
    bindVerifyButton();
  }
})();
</script>
"""

if marker in content and "window.__azazaVerifyFix" not in content:
    content = content.replace(marker, verify_js + "\n" + marker, 1)
    with open("update.sh", "w", encoding="utf-8") as f:
        f.write(content)
    print("DONE_VERIFY_BTN_FIX")
else:
    print("CHECK_VERIFY_MARKER")
