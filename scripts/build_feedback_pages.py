#!/usr/bin/env python3
"""生成三语反馈页（docs/feedback.html、feedback.zh-tw.html、feedback.en.html）。

复用 build_legal_pages.py 的页头、页脚与长文排版，正文为本脚本内维护的静态结构。
用法：python3 scripts/build_feedback_pages.py
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_legal_pages as L  # noqa: E402

ISSUES = "https://github.com/babydu/yayaji/issues"
MAIL = "yayaji@foxzzz.site"
API_URL = "https://piaoju.foxzzz.site/api/yayaji-feedback.php"

COPY_SCRIPT = """<script>
(function () {
  "use strict";
  document.querySelectorAll("[data-copy-target]").forEach(function (btn) {
    btn.addEventListener("click", function () {
      var target = document.querySelector(btn.getAttribute("data-copy-target"));
      var text = target ? target.textContent.trim() : "";
      var label = btn.textContent;
      var done = btn.getAttribute("data-copy-done") || label;
      function flash() {
        btn.textContent = done;
        setTimeout(function () {
          btn.textContent = label;
        }, 1600);
      }
      function fallback() {
        var box = document.createElement("textarea");
        box.value = text;
        box.setAttribute("readonly", "");
        box.style.position = "fixed";
        box.style.opacity = "0";
        document.body.appendChild(box);
        box.select();
        try {
          document.execCommand("copy");
        } catch (err) {
          /* 复制失败时仍提示，用户可手动选中 */
        }
        document.body.removeChild(box);
      }
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(flash, function () {
          fallback();
          flash();
        });
      } else {
        fallback();
        flash();
      }
    });
  });
})();
</script>"""

TEXTS = {
    "zh-Hans": {
        "lang": "zh-CN",
        "h1": "意见反馈",
        "intro": "芽芽记完全离线运行，不会自动上传日志或诊断信息。反馈时需要你手动补充信息。",
        "before_title": "反馈前请准备好",
        "before": [
            "应用版本号：当前为 1.0.0（应用内「我的 → 关于」可查看）。",
            "手机型号与 Android 系统版本，例如「Pixel 7 / Android 14」。",
            "问题发生的时间点与操作步骤，能稳定复现最好。",
            "截图或录屏（可选）。如需分享，请先遮住宝宝姓名、照片、出生日期等信息。",
        ],
        "issues_title": "主渠道：GitHub Issues",
        "issues_lead": "推荐在 GitHub Issues 提交，便于跟踪与回复：",
        "copy_link_lead": "如果链接打不开，可以复制后在浏览器中打开：",
        "copy_link": "复制链接",
        "copy_link_done": "已复制",
        "email_title": "邮件反馈",
        "email_lead": "不想公开时，可以直接在下面提交。内容只会发送到我们的邮箱，不会出现在网页上；如果希望收到回复，请留下邮箱。",
        "name": "称呼（选填）",
        "name_ph": "怎么称呼你",
        "email": "邮箱（选填，便于回复）",
        "type": "反馈类型",
        "types": [("issue", "问题反馈"), ("idea", "功能建议"), ("privacy", "隐私与数据"), ("other", "其他")],
        "contact": "其他联系方式（选填）",
        "contact_ph": "微信 / QQ / Telegram 等",
        "message": "反馈内容",
        "message_hint": "5–2000 字，请附版本号与机型",
        "submit": "发送反馈",
        "note": "提交即表示同意我们仅为处理本次反馈而使用上述信息。此渠道不用于紧急或医疗问题。",
        "fallback": f"也可以直接发邮件到 {MAIL}，同样请附上版本号与机型信息。",
        "copy_mail": "复制邮箱",
        "copy_mail_done": "已复制",
        "notes_title": "请注意",
        "notes": [
            "Issues 是公开页面，请不要粘贴真实姓名、照片、出生日期、住址等个人信息。",
            "应用不包含任何联网上报逻辑；表单内容仅发送到芽芽记的反馈邮箱，不会公开。",
        ],
        "js": {
            "too_short": "反馈内容至少 5 个字。",
            "bad_email": "邮箱格式不正确。",
            "sending": "正在发送…",
            "ok": "已收到，感谢你的反馈。",
            "rate": "提交过于频繁，请十分钟后再试。",
            "failed": "发送失败，请稍后重试或改用 GitHub Issues。",
            "timeout": "请求超时，请检查网络后重试，或改用 GitHub Issues。",
            "network": "网络异常，请稍后重试或改用 GitHub Issues。",
        },
    },
    "zh-Hant": {
        "lang": "zh-TW",
        "h1": "意見回饋",
        "intro": "芽芽記完全離線執行，不會自動上傳日誌或診斷資訊。回饋時需要你手動補充資訊。",
        "before_title": "回饋前請準備",
        "before": [
            "應用程式版本：目前為 1.0.0（可於應用程式內「我的 → 關於」查看）。",
            "手機型號與 Android 系統版本，例如「Pixel 7 / Android 14」。",
            "問題發生的時間點與操作步驟，能穩定重現最好。",
            "截圖或錄影（選填）。分享前請先遮住寶寶姓名、照片、出生日期等資訊。",
        ],
        "issues_title": "主要管道：GitHub Issues",
        "issues_lead": "建議在 GitHub Issues 提交，方便追蹤與回覆：",
        "copy_link_lead": "如果連結打不開，可以複製後在瀏覽器開啟：",
        "copy_link": "複製連結",
        "copy_link_done": "已複製",
        "email_title": "郵件回饋",
        "email_lead": "不想公開時，可以直接在下方提交。內容只會寄到我們的信箱，不會出現在網頁上；如果希望收到回覆，請留下信箱。",
        "name": "稱呼（選填）",
        "name_ph": "怎麼稱呼你",
        "email": "信箱（選填，方便回覆）",
        "type": "回饋類型",
        "types": [("issue", "問題回饋"), ("idea", "功能建議"), ("privacy", "隱私與資料"), ("other", "其他")],
        "contact": "其他聯絡方式（選填）",
        "contact_ph": "微信 / QQ / Telegram 等",
        "message": "回饋內容",
        "message_hint": "5–2000 字，請附版本與機型",
        "submit": "傳送回饋",
        "note": "送出即表示同意我們僅為處理本次回饋而使用上述資訊。此管道不用於緊急或醫療問題。",
        "fallback": f"也可以直接寄送電子郵件至 {MAIL}，同樣請附上版本與機型資訊。",
        "copy_mail": "複製信箱",
        "copy_mail_done": "已複製",
        "notes_title": "請注意",
        "notes": [
            "Issues 是公開頁面，請不要貼上真實姓名、照片、出生日期、住址等個人資訊。",
            "應用程式沒有任何聯網上報邏輯；表單內容僅寄到芽芽記的回饋信箱，不會公開。",
        ],
        "js": {
            "too_short": "回饋內容至少 5 個字。",
            "bad_email": "信箱格式不正確。",
            "sending": "正在傳送…",
            "ok": "已收到，感謝你的回饋。",
            "rate": "提交過於頻繁，請十分鐘後再試。",
            "failed": "傳送失敗，請稍後再試或改用 GitHub Issues。",
            "timeout": "請求逾時，請檢查網路後重試，或改用 GitHub Issues。",
            "network": "網路異常，請稍後重試或改用 GitHub Issues。",
        },
    },
    "en": {
        "lang": "en",
        "h1": "Feedback",
        "intro": "Yayaji runs fully offline and never uploads logs or diagnostics. Feedback is manual: you add the details yourself.",
        "before_title": "Before you write",
        "before": [
            "App version: currently 1.0.0 (see \u201cProfile \u2192 About\u201d in the app).",
            "Phone model and Android version, for example \u201cPixel 7 / Android 14\u201d.",
            "When it happened and what you did; a reliable reproduction helps most.",
            "Screenshots or a screen recording (optional). Mask names, photos and birth dates first.",
        ],
        "issues_title": "Main channel: GitHub Issues",
        "issues_lead": "Please file reports on GitHub Issues so they can be tracked and answered:",
        "copy_link_lead": "If the link does not open, copy it and paste it into your browser:",
        "copy_link": "Copy link",
        "copy_link_done": "Copied",
        "email_title": "Email feedback",
        "email_lead": "If you prefer not to post publicly, use the form below. It is sent only to our inbox and never shown on this site. Leave an email address if you would like a reply.",
        "name": "Name (optional)",
        "name_ph": "What should we call you?",
        "email": "Email (optional, for replies)",
        "type": "Feedback type",
        "types": [("issue", "Bug report"), ("idea", "Feature request"), ("privacy", "Privacy & data"), ("other", "Other")],
        "contact": "Other contact (optional)",
        "contact_ph": "WeChat / QQ / Telegram, etc.",
        "message": "Your feedback",
        "message_hint": "5\u20132000 characters; include the app version and phone model",
        "submit": "Send feedback",
        "note": "By submitting you agree that we may use this information only to handle your feedback. This channel is not for urgent or medical issues.",
        "fallback": f"You can also email {MAIL} directly; please include the app version and phone model.",
        "copy_mail": "Copy email",
        "copy_mail_done": "Copied",
        "notes_title": "Please note",
        "notes": [
            "Issues are public. Do not post real names, photos, birth dates or addresses.",
            "The app has no network upload logic; form content goes only to the Yayaji feedback inbox and is never published.",
        ],
        "js": {
            "too_short": "Please enter at least 5 characters.",
            "bad_email": "That email address looks invalid.",
            "sending": "Sending\u2026",
            "ok": "Received. Thank you for your feedback.",
            "rate": "Too many submissions. Please try again in ten minutes.",
            "failed": "Could not send. Please try again later or use GitHub Issues.",
            "timeout": "The request timed out. Check your connection or use GitHub Issues.",
            "network": "Network error. Please try again later or use GitHub Issues.",
        },
    },
}


def form_script(t: dict) -> str:
    """生成本页专用的提交脚本；文案按语言注入，接口地址与页面同源配置无关。"""
    js = t["js"]
    return f"""<script>
(function () {{
  "use strict";
  var form = document.getElementById("feedback-form");
  if (!form) return;
  var api = {json.dumps(API_URL)};
  var statusEl = document.getElementById("fb-status");
  var submitEl = document.getElementById("fb-submit");
  var messageEl = document.getElementById("fb-message");
  var countEl = document.getElementById("fb-count");
  var openedAt = Date.now();

  function setStatus(text, kind) {{
    statusEl.textContent = text;
    statusEl.className = "form-status" + (kind ? " is-" + kind : "");
  }}

  function updateCount() {{
    if (countEl && messageEl) {{
      countEl.textContent = messageEl.value.length + " / 2000";
    }}
  }}
  if (messageEl) {{
    messageEl.addEventListener("input", updateCount);
    updateCount();
  }}

  form.addEventListener("submit", function (event) {{
    event.preventDefault();
    var data = {{
      name: form.elements.name.value.trim(),
      email: form.elements.email.value.trim(),
      type: form.elements.type.value,
      contact: form.elements.contact.value.trim(),
      message: messageEl.value.trim(),
      lang: {json.dumps(t["lang"])},
      page: location.href,
      website: form.elements.website.value,
      elapsed_ms: Date.now() - openedAt
    }};
    if (data.message.length < 5) {{
      setStatus({json.dumps(js["too_short"])}, "error");
      messageEl.focus();
      return;
    }}
    if (data.email && !/^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$/.test(data.email)) {{
      setStatus({json.dumps(js["bad_email"])}, "error");
      return;
    }}
    submitEl.disabled = true;
    setStatus({json.dumps(js["sending"])}, "");
    var controller = new AbortController();
    var timer = setTimeout(function () {{ controller.abort(); }}, 20000);
    fetch(api, {{
      method: "POST",
      headers: {{ "Content-Type": "application/json" }},
      body: JSON.stringify(data),
      signal: controller.signal
    }}).then(function (response) {{
      clearTimeout(timer);
      return response.json().catch(function () {{
        return {{ ok: false, message: {json.dumps(js["failed"])} }};
      }}).then(function (body) {{
        return {{ status: response.status, body: body }};
      }});
    }}).then(function (result) {{
      submitEl.disabled = false;
      if (result.body && result.body.ok) {{
        form.reset();
        updateCount();
        setStatus({json.dumps(js["ok"])}, "ok");
      }} else if (result.status === 429) {{
        setStatus({json.dumps(js["rate"])}, "error");
      }} else {{
        setStatus((result.body && result.body.message) || {json.dumps(js["failed"])}, "error");
      }}
    }}).catch(function (error) {{
      clearTimeout(timer);
      submitEl.disabled = false;
      setStatus(error && error.name === "AbortError" ? {json.dumps(js["timeout"])} : {json.dumps(js["network"])}, "error");
    }});
  }});
}})();
</script>"""


def form_html(t: dict) -> str:
    options = "\n".join(
        f'            <option value="{value}">{label}</option>' for value, label in t["types"]
    )
    return f"""      <form class="feedback-form" id="feedback-form" novalidate>
        <input class="feedback-hp" type="text" name="website" tabindex="-1" autocomplete="off" aria-hidden="true">
        <div class="form-row">
          <label for="fb-name">{t["name"]}</label>
          <input id="fb-name" name="name" type="text" maxlength="40" autocomplete="name" placeholder="{t["name_ph"]}">
        </div>
        <div class="form-row">
          <label for="fb-email">{t["email"]}</label>
          <input id="fb-email" name="email" type="email" maxlength="120" autocomplete="email" inputmode="email" placeholder="you@example.com">
        </div>
        <div class="form-row">
          <label for="fb-type">{t["type"]}</label>
          <select id="fb-type" name="type">
{options}
          </select>
        </div>
        <div class="form-row">
          <label for="fb-contact">{t["contact"]}</label>
          <input id="fb-contact" name="contact" type="text" maxlength="120" placeholder="{t["contact_ph"]}">
        </div>
        <div class="form-row">
          <label for="fb-message">{t["message"]} <span class="form-hint">{t["message_hint"]}</span></label>
          <textarea id="fb-message" name="message" rows="7" maxlength="2000" required></textarea>
          <p class="form-count" id="fb-count" aria-live="polite">0 / 2000</p>
        </div>
        <div class="form-actions">
          <button class="btn btn-primary" type="submit" id="fb-submit">{t["submit"]}</button>
          <p class="form-status" id="fb-status" role="status" aria-live="polite"></p>
        </div>
        <p class="form-note">{t["note"]}</p>
      </form>
      <p>{t["fallback"]}</p>
      <p class="feedback-copy"><code id="feedback-mail">{MAIL}</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-mail" data-copy-done="{t["copy_mail_done"]}">{t["copy_mail"]}</button></p>"""


def body(t: dict) -> str:
    before = "\n".join(f"        <li>{item}</li>" for item in t["before"])
    notes = "\n".join(f"        <li>{item}</li>" for item in t["notes"])
    return f"""      <h1>{t["h1"]}</h1>
      <p>{t["intro"]}</p>
      <h2>{t["before_title"]}</h2>
      <ul>
{before}
      </ul>
      <h2>{t["issues_title"]}</h2>
      <p>{t["issues_lead"]}<a href="{ISSUES}" rel="noopener" target="_blank">{ISSUES}</a></p>
      <p>{t["copy_link_lead"]}</p>
      <p class="feedback-copy"><code id="feedback-url">{ISSUES}</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-url" data-copy-done="{t["copy_link_done"]}">{t["copy_link"]}</button></p>
      <h2>{t["email_title"]}</h2>
      <p>{t["email_lead"]}</p>
{form_html(t)}
      <h2>{t["notes_title"]}</h2>
      <ul>
{notes}
      </ul>
{COPY_SCRIPT}
{form_script(t)}"""


def main() -> None:
    for key, text in TEXTS.items():
        cfg = L.LANGS[key]
        page_body = body(text)
        out = L.DOCS / cfg["files"]["feedback"]
        out.write_text(L.page(cfg, "feedback", page_body), encoding="utf-8")
        print(f"{out.relative_to(L.ROOT)}")


if __name__ == "__main__":
    main()
