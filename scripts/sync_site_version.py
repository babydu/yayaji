#!/usr/bin/env python3
"""按 pubspec.yaml 版本号生成 docs/version.json，并同步站点静态兜底文案。

下载地址固定拼成 CNB Release 的稳定链接：
    https://cnb.cool/<repo>/-/releases/download/<tag>/<apk_name>
不再调用 GitHub API，也不会写入 GitHub 下载地址或临时签名地址（asset.cnb.cool）。

用法：
    python3 scripts/sync_site_version.py

环境变量：
    CNB_REPO    CNB 仓库 slug，默认 foxzzz.site/yayaji
"""

import json
import os
import re
import sys
from datetime import date
from pathlib import Path

REPO = os.environ.get("CNB_REPO", "foxzzz.site/yayaji")
WEB_BASE = "https://cnb.cool"
ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
VERSION_FILE = DOCS / "version.json"
PUBSPEC = ROOT / "pubspec.yaml"
PAGES = ["index.html", "zh-tw.html", "en.html"]
LLMS_TXT = DOCS / "llms.txt"


def pubspec_version() -> tuple[str, int]:
    if not PUBSPEC.exists():
        sys.exit("缺少 pubspec.yaml，无法确定版本号")
    match = re.search(r"^version:\s*([\w.\-]+)\+(\d+)\s*$", PUBSPEC.read_text(encoding="utf-8"), re.M)
    if not match:
        sys.exit("pubspec.yaml 里没有形如 `version: 1.0.0+10000` 的版本号")
    return match.group(1), int(match.group(2))


def size_label(num_bytes: int) -> str:
    return f"{num_bytes / 1_000_000:.1f} MB"


def build_payload(previous: dict) -> dict:
    version, version_code = pubspec_version()
    tag = f"v{version}"
    default_apk = f"yayaji-{version}-arm64-v8a-release.apk"
    if previous.get("version") == version and previous.get("apk_name"):
        apk_name = previous["apk_name"]
    else:
        apk_name = default_apk

    apk_path = ROOT / "dist" / apk_name
    if apk_path.exists():
        apk_size = apk_path.stat().st_size
    elif previous.get("apk_name") == apk_name and isinstance(previous.get("apk_size_bytes"), int):
        apk_size = previous["apk_size_bytes"]
    else:
        apk_size = None

    if previous.get("version") == version and previous.get("released_at"):
        released_at = previous["released_at"]
    else:
        released_at = date.today().isoformat()

    return {
        "version": version,
        "version_code": version_code,
        "tag": tag,
        "released_at": released_at,
        "release_url": f"{WEB_BASE}/{REPO}/-/releases/tag/{tag}",
        "apk_name": apk_name,
        "apk_size_bytes": apk_size,
        "apk_size_label": size_label(apk_size) if isinstance(apk_size, int) else previous.get("apk_size_label"),
        "download_url": f"{WEB_BASE}/{REPO}/-/releases/download/{tag}/{apk_name}",
    }


def patch_html(html: str, data: dict) -> str:
    version = data["version"]
    pairs = [
        (r'(<span data-version>)([^<]*)(</span>)', f"v{version}"),
        (r'(<span data-version-code>)([^<]*)(</span>)', str(data.get("version_code") or "")),
        (r'(<strong data-version>)([^<]*)(</strong>)', f"v{version}"),
        (r'(<span data-version-plain>)([^<]*)(</span>)', version),
        (r'(<strong data-apk-size>)([^<]*)(</strong>)', data.get("apk_size_label") or ""),
        (r'(<span data-apk-size>)([^<]*)(</span>)', data.get("apk_size_label") or ""),
        (r'(<p class="file" data-apk-name>)([^<]*)(</p>)', data.get("apk_name") or ""),
    ]
    for pattern, value in pairs:
        if not value:
            continue
        html = re.sub(pattern, lambda m, v=value: f"{m.group(1)}{v}{m.group(3)}", html)

    if data.get("download_url"):
        html = re.sub(
            r'href="[^"]*"([^>]*\bdata-download-link\b)',
            lambda m: f'href="{data["download_url"]}"{m.group(1)}',
            html,
        )

    # JSON-LD 里的版本与下载地址同样跟着版本走，始终指向 CNB。
    html = re.sub(r'("softwareVersion":\s*")[^"]*(")', lambda m: f"{m.group(1)}{version}{m.group(2)}", html)
    if data.get("download_url"):
        html = re.sub(
            r'("downloadUrl":\s*")[^"]*(")',
            lambda m: f'{m.group(1)}{data["download_url"]}{m.group(2)}',
            html,
        )
    if data.get("release_url"):
        html = re.sub(
            r'("installUrl":\s*")[^"]*(")',
            lambda m: f'{m.group(1)}{data["release_url"]}{m.group(2)}',
            html,
        )
    return html


def patch_llms_txt(text: str, data: dict) -> str:
    version = data["version"]
    code = data.get("version_code")
    size = data.get("apk_size_label")
    text = re.sub(
        r"(当前版本 )\d+(?:\.\d+)*(（versionCode )\d+(），)",
        lambda m: f"{m.group(1)}{version}{m.group(2)}{code}{m.group(3)}",
        text,
    )
    if size:
        text = re.sub(
            r"(当前版本：)\d+(?:\.\d+)*(（versionCode )\d+(），APK 约 )[^\s]+?(?= MB)",
            lambda m: f"{m.group(1)}{version}{m.group(2)}{code}{m.group(3)}{size.replace(' MB', '')}",
            text,
        )
    if data.get("release_url"):
        text = re.sub(
            r"(下载：)https://[^\s]+",
            lambda m: f"{m.group(1)}{data['release_url']}",
            text,
        )
    return text


def main() -> None:
    previous = {}
    if VERSION_FILE.exists():
        try:
            previous = json.loads(VERSION_FILE.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            print("警告：现有 version.json 不是合法 JSON，将重新生成")

    data = build_payload(previous)
    VERSION_FILE.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"已写入 docs/version.json：{data['tag']}（{data['released_at']}）")

    for name in PAGES:
        path = DOCS / name
        if not path.exists():
            continue
        before = path.read_text(encoding="utf-8")
        after = patch_html(before, data)
        if after != before:
            path.write_text(after, encoding="utf-8")
            print(f"已同步静态兜底文案：docs/{name}")

    if LLMS_TXT.exists():
        before = LLMS_TXT.read_text(encoding="utf-8")
        after = patch_llms_txt(before, data)
        if after != before:
            LLMS_TXT.write_text(after, encoding="utf-8")
            print("已同步静态兜底文案：docs/llms.txt")


if __name__ == "__main__":
    main()
