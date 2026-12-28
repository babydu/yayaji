#!/usr/bin/env python3
"""从 GitHub 最新 Release 生成 docs/version.json，并同步三个语言页面的静态兜底文案。

用法：
    GH_TOKEN=xxx python3 scripts/sync_site_version.py

环境变量：
    GH_TOKEN / GITHUB_TOKEN  访问 GitHub API 的令牌（workflow 里用内置 token）
    GITHUB_REPOSITORY        owner/repo，默认 babydu/yayaji
"""

import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

REPO = os.environ.get("GITHUB_REPOSITORY", "babydu/yayaji")
API = "https://api.github.com"
DOCS = Path(__file__).resolve().parent.parent / "docs"
VERSION_FILE = DOCS / "version.json"
PUBSPEC = Path(__file__).resolve().parent.parent / "pubspec.yaml"
PAGES = ["index.html", "zh-tw.html", "en.html"]
LLMS_TXT = DOCS / "llms.txt"


def pubspec_version_code() -> int | None:
    """从 pubspec.yaml 的 `version: X.Y.Z+N` 取 versionCode（N）。

    页面展示的是应用版本码（AAB / 应用内「关于」的 10000），
    与 split-per-abi 产物按 ABI 加偏移后的 12000 不是同一个值。
    """
    if not PUBSPEC.exists():
        return None
    match = re.search(r"^version:\s*[\w.\-]+\+(\d+)\s*$", PUBSPEC.read_text(encoding="utf-8"), re.M)
    return int(match.group(1)) if match else None


def token() -> str:
    value = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if not value:
        sys.exit("缺少 GH_TOKEN / GITHUB_TOKEN 环境变量")
    return value


def latest_release() -> dict:
    req = urllib.request.Request(
        f"{API}/repos/{REPO}/releases/latest",
        headers={
            "Authorization": f"Bearer {token()}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "yayaji-site-version-sync",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return json.load(resp)
    except urllib.error.HTTPError as exc:
        sys.exit(f"获取最新 Release 失败：HTTP {exc.code} {exc.read().decode('utf-8', 'ignore')}")


def size_label(num_bytes: int) -> str:
    return f"{num_bytes / 1_000_000:.1f} MB"


def build_payload(release: dict, previous: dict) -> dict:
    tag = (release.get("tag_name") or "").strip()
    if not tag:
        sys.exit("Release 缺少 tag_name，无法确定版本号")
    version = tag[1:] if tag[:1] in ("v", "V") else tag
    published = (release.get("published_at") or "")[:10]

    assets = [a for a in release.get("assets") or [] if (a.get("name") or "").lower().endswith(".apk")]
    assets.sort(key=lambda a: a["name"])

    if assets:
        apk = assets[0]
        apk_name = apk["name"]
        apk_size = apk.get("size")
        download_url = apk.get("browser_download_url")
    else:
        # 没有 APK 资产时保留上一份记录，避免写入空链接把下载入口打坏。
        print("注意：该 Release 没有 .apk 资产，沿用上一份 APK 信息")
        apk_name = previous.get("apk_name")
        apk_size = previous.get("apk_size_bytes")
        download_url = previous.get("download_url")

    return {
        "version": version,
        "version_code": pubspec_version_code() or previous.get("version_code"),
        "tag": tag,
        "released_at": published,
        "release_url": release.get("html_url") or f"https://github.com/{REPO}/releases/tag/{tag}",
        "apk_name": apk_name,
        "apk_size_bytes": apk_size,
        "apk_size_label": size_label(apk_size) if isinstance(apk_size, int) else previous.get("apk_size_label"),
        "download_url": download_url,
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

    # JSON-LD 里的版本与下载地址同样跟着 Release 走。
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
            r"(下载：)https://github\.com/[^/]+/[^/]+/releases/tag/[^\s]+",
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

    data = build_payload(latest_release(), previous)
    VERSION_FILE.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"已写入 docs/version.json：v{data['version']}（{data['released_at']}）")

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
