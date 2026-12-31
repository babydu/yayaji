#!/usr/bin/env python3
"""把 assets/legal/*.md 生成三语隐私政策页与用户协议页（docs/*.html）。

条款正文按原样由 Markdown 转换，不改写文字；只套用站点已有的页头、页脚与排版样式。
用法：python3 scripts/build_legal_pages.py
"""

import re
from pathlib import Path

import markdown

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
LEGAL = ROOT / "assets" / "legal"
BASE = "https://yayaji.foxzzz.site/"

GITHUB_SVG = (
    '<svg width="15" height="15" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">'
    '<path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 '
    "0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53."
    "63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 "
    "0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82a7.4 7.4 0 0 1 2-.27c.68 0 1.36.09 "
    "2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 "
    "3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8Z"
    '"/></svg>'
)

LANGS = {
    "zh-Hans": {
        "lang": "zh-CN",
        "og": "zh_CN",
        "site": "芽芽记",
        "brand": "芽芽记 <small>Yayaji</small>",
        "brand_aria": "芽芽记首页",
        "nav_aria": "主导航",
        "nav": [("功能", "#features"), ("截图", "#screens"), ("路线图", "#roadmap"), ("下载", "#download")],
        "lang_aria": "语言切换",
        "lang_labels": ["简", "繁", "EN"],
        "footer_desc": "一款完全离线的育儿记录 App",
        "footer_aria": "页脚导航",
        "privacy": "隐私政策",
        "terms": "用户协议",
        "feedback": "反馈",
        "about": "关于",
        "footer_lang": ["繁體中文", "English"],
        "bottom": "© 2026 babydu · 芽芽记不是医疗器械，健康提示不构成诊断。",
        "bottom_note": "本站为静态页面，未接入统计脚本。",
        "back": "← 返回首页",
        "files": {"privacy": "privacy.html", "terms": "terms.html", "feedback": "feedback.html"},
        "index": "index.html",
        "titles": {"privacy": "隐私政策 · 芽芽记", "terms": "用户协议 · 芽芽记", "feedback": "意见反馈 · 芽芽记"},
        "descs": {
            "privacy": "芽芽记隐私政策：完全离线运行，不在服务器收集、存储或处理你的任何信息。",
            "terms": "芽芽记用户协议：许可范围、数据归属、医疗免责与责任限制。",
            "feedback": "芽芽记意见反馈：提交问题前需要准备的版本与机型信息，以及 GitHub Issues 反馈渠道。",
        },
    },
    "zh-Hant": {
        "lang": "zh-TW",
        "og": "zh_TW",
        "site": "芽芽記",
        "brand": "芽芽記 <small>Yayaji</small>",
        "brand_aria": "芽芽記首頁",
        "nav_aria": "主要導覽",
        "nav": [("功能", "#features"), ("截圖", "#screens"), ("路線圖", "#roadmap"), ("下載", "#download")],
        "lang_aria": "語言切換",
        "lang_labels": ["簡", "繁", "EN"],
        "footer_desc": "一款完全離線的育兒記錄 App",
        "footer_aria": "頁尾導覽",
        "privacy": "隱私政策",
        "terms": "使用者條款",
        "feedback": "意見回饋",
        "about": "關於",
        "footer_lang": ["简体中文", "English"],
        "bottom": "© 2026 babydu · 芽芽記不是醫療器材，健康提示不構成診斷。",
        "bottom_note": "本站為靜態頁面，未接入統計腳本。",
        "back": "← 返回首頁",
        "files": {"privacy": "privacy.zh-tw.html", "terms": "terms.zh-tw.html", "feedback": "feedback.zh-tw.html"},
        "index": "zh-tw.html",
        "titles": {"privacy": "隱私政策 · 芽芽記", "terms": "使用者條款 · 芽芽記", "feedback": "意見回饋 · 芽芽記"},
        "descs": {
            "privacy": "芽芽記隱私政策：完全離線執行，不在伺服器收集、儲存或處理你的任何資訊。",
            "terms": "芽芽記使用者條款：授權範圍、資料歸屬、醫療免責與責任限制。",
            "feedback": "芽芽記意見回饋：提交問題前需要準備的版本與機型資訊，以及 GitHub Issues 回饋管道。",
        },
    },
    "en": {
        "lang": "en",
        "og": "en_US",
        "site": "Yayaji",
        "brand": "Yayaji <small>芽芽记</small>",
        "brand_aria": "Yayaji home",
        "nav_aria": "Main navigation",
        "nav": [("Features", "#features"), ("Screens", "#screens"), ("Roadmap", "#roadmap"), ("Download", "#download")],
        "lang_aria": "Language",
        "lang_labels": ["简", "繁", "EN"],
        "footer_desc": "A fully offline baby journal app",
        "footer_aria": "Footer navigation",
        "privacy": "Privacy policy",
        "terms": "User agreement",
        "about": "About",
        "feedback": "Feedback",
        "footer_lang": ["简体中文", "繁體中文"],
        "bottom": "© 2026 babydu · Yayaji is not a medical device; health hints are not a diagnosis.",
        "bottom_note": "This site is static and runs no analytics.",
        "back": "← Back to home",
        "files": {"privacy": "privacy.en.html", "terms": "terms.en.html", "feedback": "feedback.en.html"},
        "index": "en.html",
        "titles": {"privacy": "Privacy policy · Yayaji", "terms": "User agreement · Yayaji", "feedback": "Feedback · Yayaji"},
        "descs": {
            "privacy": "Yayaji privacy policy: fully offline, no data is collected, stored or processed on any server.",
            "terms": "Yayaji user agreement: license scope, data ownership, medical disclaimer and liability limits.",
            "feedback": "Yayaji feedback: what to include in a report, and where to file it on GitHub Issues.",
        },
    },
}

SOURCES = {
    "privacy": "privacy-policy.{lang}.md",
    "terms": "user-agreement.{lang}.md",
}


def alternates(cfg: dict, kind: str) -> str:
    files = cfg["files"]
    order = [("zh-CN", "zh-Hans"), ("zh-TW", "zh-Hant"), ("en", "en")]
    lines = []
    for hreflang, key in order:
        lines.append(
            f'  <link rel="alternate" hreflang="{hreflang}" href="{BASE}{LANGS[key]["files"][kind]}">'
        )
    lines.append(f'  <link rel="alternate" hreflang="x-default" href="{BASE}{files[kind]}">')
    return "\n".join(lines)


def header(cfg: dict, kind: str) -> str:
    nav = "\n".join(
        f'        <a href="{cfg["index"]}{href}">{label}</a>'
        for label, href in cfg["nav"]
    )
    keys = ["zh-Hans", "zh-Hant", "en"]
    hrefs = [LANGS[k]["files"][kind] for k in keys]
    current = cfg["files"][kind]
    lang_links = []
    for idx, (label, href) in enumerate(zip(cfg["lang_labels"], hrefs)):
        hreflang = ["zh-CN", "zh-TW", "en"][idx]
        mark = ' aria-current="page"' if href == current else ""
        lang_links.append(
            f'          <a href="{href}" hreflang="{hreflang}" lang="{["zh-CN", "zh-TW", "en"][idx]}"{mark}>{label}</a>'
        )
    return f"""  <header class="site-header">
    <div class="wrap header-inner">
      <a class="brand" href="{cfg["index"]}" aria-label="{cfg["brand_aria"]}">
        <img src="assets/icon.png" width="30" height="30" alt="">
        <span>{cfg["brand"]}</span>
      </a>
      <nav class="nav" aria-label="{cfg["nav_aria"]}">
{nav}
      </nav>
      <div class="header-actions">
        <nav class="lang-group" aria-label="{cfg["lang_aria"]}">
{chr(10).join(lang_links)}
        </nav>
        <a class="icon-link" href="https://github.com/babydu/yayaji" aria-label="GitHub" rel="noopener">
          {GITHUB_SVG}
          <span class="sr-only">GitHub</span>
        </a>
      </div>
    </div>
  </header>
"""


def footer(cfg: dict, kind: str) -> str:
    langs = [LANGS["zh-Hant"], LANGS["en"]] if cfg is LANGS["zh-Hans"] else (
        [LANGS["zh-Hans"], LANGS["en"]] if cfg is LANGS["zh-Hant"] else [LANGS["zh-Hans"], LANGS["zh-Hant"]]
    )
    lang_links = "\n".join(
        f'          <a href="{o["files"][kind]}" hreflang="{o["lang"]}" lang="{o["lang"]}">{label}</a>'
        for o, label in zip(langs, cfg["footer_lang"])
    )
    entries = [
        ("privacy", cfg["files"]["privacy"], cfg["privacy"]),
        ("terms", cfg["files"]["terms"], cfg["terms"]),
        ("feedback", cfg["files"]["feedback"], cfg["feedback"]),
        ("about", "https://github.com/babydu/yayaji#readme", cfg["about"]),
    ]
    link_lines = []
    for key, href, label in entries:
        mark = ' aria-current="page"' if key == kind else ""
        rel = ' rel="noopener"' if key == "about" else ""
        link_lines.append(f'          <a href="{href}"{rel}{mark}>{label}</a>')
    legal_links = "\n".join(link_lines)
    return f"""  <footer class="site-footer">
    <div class="wrap">
      <div class="footer-top">
        <div class="footer-brand">
          <img src="assets/icon.png" width="24" height="24" alt="">
          <div>
            {cfg["site"]} Yayaji
            <p>{cfg["footer_desc"]}</p>
          </div>
        </div>
        <nav class="footer-links" aria-label="{cfg["footer_aria"]}">
{legal_links}
          <a href="https://github.com/babydu/yayaji" rel="noopener">GitHub</a>
          <a href="https://cnb.cool/foxzzz.site/yayaji/-/releases" rel="noopener">Releases</a>
          <a href="https://github.com/babydu/yayaji/blob/main/LICENSE" rel="noopener">MIT</a>
{lang_links}
        </nav>
      </div>
      <div class="footer-bottom">
        <span>{cfg["bottom"]}</span>
      </div>
    </div>
  </footer>
"""


def page(cfg: dict, kind: str, body: str) -> str:
    title = cfg["titles"][kind]
    desc = cfg["descs"][kind]
    slug = cfg["files"][kind]
    return f"""<!DOCTYPE html>
<html lang="{cfg["lang"]}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{title}</title>
  <meta name="description" content="{desc}">
  <link rel="canonical" href="{BASE}{slug}">
{alternates(cfg, kind)}
  <meta name="theme-color" content="#faf7f1">
  <link rel="icon" href="assets/icon.png" type="image/png">
  <link rel="apple-touch-icon" href="assets/icon.png">
  <link rel="stylesheet" href="style.css">
  <meta property="og:type" content="article">
  <meta property="og:site_name" content="{cfg["site"]}">
  <meta property="og:locale" content="{cfg["og"]}">
  <meta property="og:title" content="{title}">
  <meta property="og:url" content="{BASE}{slug}">
  <meta name="twitter:card" content="summary">
  <script
    defer
    src="https://vibefriends.com/telemetry/v1.js"
    data-vc-product-id="cmyayyue8006p01o1zsh7wkvk"
    data-vc-auth-key="vc_web_jOMhGW2Er73i5rXeJ3r9kyVJxa4uH9sRpnKvT-XIdpU"
  ></script>
</head>
<body>
{header(cfg, kind)}
  <main id="main">
    <article class="legal wrap">
      <a class="legal-back" href="{cfg["index"]}">{cfg["back"]}</a>
      <div class="legal-body">
{body}
      </div>
    </article>
  </main>
{footer(cfg, kind)}
</body>
</html>
"""


def convert(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    html = markdown.markdown(text, extensions=["sane_lists"])
    return "\n".join("        " + line if line.strip() else "" for line in html.splitlines())


def main() -> None:
    for key, cfg in LANGS.items():
        for kind, pattern in SOURCES.items():
            src = LEGAL / pattern.format(lang=key)
            if not src.exists():
                raise SystemExit(f"缺少条款源文件：{src}")
            out = DOCS / cfg["files"][kind]
            out.write_text(page(cfg, kind, convert(src)), encoding="utf-8")
            print(f"{out.relative_to(ROOT)}  <-  {src.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
