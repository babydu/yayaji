#!/usr/bin/env python3
"""生成三语反馈页（docs/feedback.html、feedback.zh-tw.html、feedback.en.html）。

复用 build_legal_pages.py 的页头、页脚与长文排版，正文为本脚本内维护的静态结构。
用法：python3 scripts/build_feedback_pages.py
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_legal_pages as L  # noqa: E402

ISSUES = "https://github.com/babydu/yayaji/issues"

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

BODIES = {
    "zh-Hans": f"""      <h1>意见反馈</h1>
      <p>芽芽记完全离线运行，不会自动上传日志或诊断信息。反馈时需要你手动把信息贴到公开页面。</p>
      <h2>反馈前请准备好</h2>
      <ul>
        <li>应用版本号：当前为 1.0.0（应用内「我的 → 关于」可查看）。</li>
        <li>手机型号与 Android 系统版本，例如「Pixel 7 / Android 14」。</li>
        <li>问题发生的时间点与操作步骤，能稳定复现最好。</li>
        <li>截图或录屏（可选）。如需分享，请先遮住宝宝姓名、照片、出生日期等信息。</li>
      </ul>
      <h2>主渠道：GitHub Issues</h2>
      <p>推荐在 GitHub Issues 提交，便于跟踪与回复：<a href="{ISSUES}" rel="noopener" target="_blank">{ISSUES}</a></p>
      <p>如果链接打不开，可以复制后在浏览器中打开：</p>
      <p class="feedback-copy"><code id="feedback-url">{ISSUES}</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-url" data-copy-done="已复制">复制链接</button></p>
      <h2>邮件反馈</h2>
      <p>也可以直接发邮件到 <a href="mailto:yayaji@foxzzz.site">yayaji@foxzzz.site</a>，同样请附上版本号与机型信息。</p>
      <p class="feedback-copy"><code id="feedback-mail">yayaji@foxzzz.site</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-mail" data-copy-done="已复制">复制邮箱</button></p>
      <h2>请注意</h2>
      <ul>
        <li>Issues 是公开页面，请不要粘贴真实姓名、照片、出生日期、住址等个人信息。</li>
        <li>应用不包含任何联网上报逻辑；你粘贴的内容是唯一会被公开的信息。</li>
      </ul>
{COPY_SCRIPT}""",
    "zh-Hant": f"""      <h1>意見回饋</h1>
      <p>芽芽記完全離線執行，不會自動上傳日誌或診斷資訊。回饋時需要你手動把資訊貼到公開頁面。</p>
      <h2>回饋前請準備</h2>
      <ul>
        <li>應用程式版本：目前為 1.0.0（可於應用程式內「我的 → 關於」查看）。</li>
        <li>手機型號與 Android 系統版本，例如「Pixel 7 / Android 14」。</li>
        <li>問題發生的時間點與操作步驟，能穩定重現最好。</li>
        <li>截圖或錄影（選填）。分享前請先遮住寶寶姓名、照片、出生日期等資訊。</li>
      </ul>
      <h2>主要管道：GitHub Issues</h2>
      <p>建議在 GitHub Issues 提交，方便追蹤與回覆：<a href="{ISSUES}" rel="noopener" target="_blank">{ISSUES}</a></p>
      <p>如果連結打不開，可以複製後在瀏覽器開啟：</p>
      <p class="feedback-copy"><code id="feedback-url">{ISSUES}</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-url" data-copy-done="已複製">複製連結</button></p>
      <h2>郵件回饋</h2>
      <p>也可以直接寄送電子郵件至 <a href="mailto:yayaji@foxzzz.site">yayaji@foxzzz.site</a>，同樣請附上版本與機型資訊。</p>
      <p class="feedback-copy"><code id="feedback-mail">yayaji@foxzzz.site</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-mail" data-copy-done="已複製">複製信箱</button></p>
      <h2>請注意</h2>
      <ul>
        <li>Issues 是公開頁面，請不要貼上真實姓名、照片、出生日期、住址等個人資訊。</li>
        <li>應用程式沒有任何聯網上報邏輯；你貼上的內容是唯一會被公開的資訊。</li>
      </ul>
{COPY_SCRIPT}""",
    "en": f"""      <h1>Feedback</h1>
      <p>Yayaji runs fully offline and never uploads logs or diagnostics. Feedback is manual: you paste the details into a public page yourself.</p>
      <h2>Before you write</h2>
      <ul>
        <li>App version: currently 1.0.0 (see "Profile → About" in the app).</li>
        <li>Phone model and Android version, for example "Pixel 7 / Android 14".</li>
        <li>When it happened and what you did; a reliable reproduction helps most.</li>
        <li>Screenshots or a screen recording (optional). Mask names, photos and birth dates first.</li>
      </ul>
      <h2>Main channel: GitHub Issues</h2>
      <p>Please file reports on GitHub Issues so they can be tracked and answered: <a href="{ISSUES}" rel="noopener" target="_blank">{ISSUES}</a></p>
      <p>If the link does not open, copy it and paste it into your browser:</p>
      <p class="feedback-copy"><code id="feedback-url">{ISSUES}</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-url" data-copy-done="Copied">Copy link</button></p>
      <h2>Email feedback</h2>
      <p>You can also email <a href="mailto:yayaji@foxzzz.site">yayaji@foxzzz.site</a> directly; please include the version and phone model as well.</p>
      <p class="feedback-copy"><code id="feedback-mail">yayaji@foxzzz.site</code><button class="btn btn-ghost" type="button" data-copy-target="#feedback-mail" data-copy-done="Copied">Copy email</button></p>
      <h2>Please note</h2>
      <ul>
        <li>Issues are public. Do not post real names, photos, birth dates or addresses.</li>
        <li>The app has no network upload logic; whatever you paste is the only thing made public.</li>
      </ul>
{COPY_SCRIPT}""",
}


def main() -> None:
    for key, body in BODIES.items():
        cfg = L.LANGS[key]
        out = L.DOCS / cfg["files"]["feedback"]
        out.write_text(L.page(cfg, "feedback", body), encoding="utf-8")
        print(f"{out.relative_to(L.ROOT)}")


if __name__ == "__main__":
    main()
