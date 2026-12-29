#!/usr/bin/env python3
"""把已构建的签名 APK 发布到 CNB Releases（创建/更新 Release 并上传附件）。

release 签名材料在仓库外（~/.yayaji/keystore.properties 与 yayaji-release.jks），
CNB 流水线拿不到签名密钥，因此由本地构建脚本（scripts/build_release.sh）
调用本脚本，通过 CNB OpenAPI 完成 Release 与附件上传。

发布行为保持幂等：
- Releases 已存在时用 PATCH 更新，不删除已有附件（对应 git:release 的 overlying 语义）；
- 同名附件已存在且大小、SHA-256 一致时跳过重复上传。

用法：
    python3 scripts/publish_cnb_release.py --version 1.0.0
    python3 scripts/publish_cnb_release.py --version 1.0.0 --apk dist/yayaji-1.0.0-arm64-v8a-release.apk --notes-file notes.md

令牌：
    CNB_TOKEN 环境变量，或 ~/.cnb/token（cnb CLI 登录态）。
GitHub 同步：
    默认用 CNB 流水线推送 Tag 时的 api_trigger_sync_github_release 同步附件到 GitHub Release；
    本地发布若已配置 GITHUB_TOKEN/GH_TOKEN（或 ~/.config/gh/hosts.yml），也会直接同步，
    设置 SKIP_GITHUB_SYNC=1 可跳过。
"""

import argparse
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_REPO = "foxzzz.site/yayaji"
API_BASE = "https://api.cnb.cool"
WEB_BASE = "https://cnb.cool"
ACCEPT = "application/vnd.cnb.api+json"


def load_token() -> str:
    token = (os.environ.get("CNB_TOKEN") or "").strip()
    if token:
        return token
    token_file = Path(os.environ.get("CNB_TOKEN_FILE", "~/.cnb/token")).expanduser()
    if token_file.exists():
        try:
            data = json.loads(token_file.read_text(encoding="utf-8"))
            token = data["auths"]["cnb.cool"]["access_token"]
        except (json.JSONDecodeError, KeyError):
            token = token_file.read_text(encoding="utf-8").strip()
        if token:
            return token
    sys.exit("缺少 CNB 访问令牌：请设置 CNB_TOKEN 或先登录 cnb CLI（~/.cnb/token）")


def api(method: str, path_or_url: str, body: dict | None = None, token: str | None = None) -> dict | None:
    url = path_or_url if path_or_url.startswith("http") else API_BASE + path_or_url
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"Accept": ACCEPT, "User-Agent": "yayaji-release-publisher"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            raw = resp.read()
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", "ignore")
        raise RuntimeError(f"CNB API {method} {url} 失败：HTTP {exc.code} {detail}") from exc
    return json.loads(raw) if raw else None


def get_release(repo: str, tag: str, token: str) -> dict | None:
    try:
        return api("GET", f"/{repo}/-/releases/tags/{tag}", token=token)
    except RuntimeError as exc:
        if "HTTP 404" in str(exc):
            return None
        raise


def pubspec_version_code() -> int | None:
    pubspec = ROOT / "pubspec.yaml"
    if not pubspec.exists():
        return None
    match = re.search(r"^version:\s*[\w.\-]+\+(\d+)\s*$", pubspec.read_text(encoding="utf-8"), re.M)
    return int(match.group(1)) if match else None


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def size_label(num_bytes: int) -> str:
    return f"{num_bytes / 1_000_000:.1f} MB"


def default_notes(tag: str, apk_name: str, apk_size: int, apk_sha: str, repo: str) -> str:
    version = tag[1:] if tag[:1] in ("v", "V") else tag
    code = pubspec_version_code()
    code_part = f"（versionCode {code}）" if code is not None else ""
    download_url = f"{WEB_BASE}/{repo}/-/releases/download/{tag}/{apk_name}"
    tag_url = f"{WEB_BASE}/{repo}/-/releases/tag/{tag}"
    return (
        f"芽芽记 Yayaji v{version}{code_part}。\n\n"
        f"- 安装包：`{apk_name}`\n"
        f"- 大小：{apk_size:,} 字节（{size_label(apk_size)}）\n"
        f"- SHA-256：`{apk_sha}`\n"
        f"- 下载：{download_url}\n"
        f"- 版本页：{tag_url}\n"
    )


def ensure_release(repo: str, tag: str, name: str, body: str, token: str) -> dict:
    release = get_release(repo, tag, token)
    if release:
        # 与 git:release overlying: true 一致：只更新元信息，不删除已有附件。
        api(
            "PATCH",
            f"/{repo}/-/releases/{release['id']}",
            {"name": name, "body": body, "make_latest": "true"},
            token=token,
        )
        release = get_release(repo, tag, token)
        print(f"已更新 Release {tag}（保留现有附件）")
    else:
        release = api(
            "POST",
            f"/{repo}/-/releases",
            {
                "tag_name": tag,
                "name": name,
                "body": body,
                "prerelease": False,
                "make_latest": "true",
            },
            token=token,
        )
        print(f"已创建 Release {tag}")
    return release


def upload_asset(repo: str, release: dict, apk: Path, token: str) -> None:
    apk_name = apk.name
    size = apk.stat().st_size
    sha = sha256_file(apk)
    existing = next((a for a in (release.get("assets") or []) if a.get("name") == apk_name), None)
    if existing and existing.get("size") == size and existing.get("hash_value") == sha:
        print(f"附件 {apk_name} 已存在且 SHA-256 一致，跳过上传")
        return

    upload = api(
        "POST",
        f"/{repo}/-/releases/{release['id']}/asset-upload-url",
        {"asset_name": apk_name, "size": size, "overwrite": True, "ttl": 0},
        token=token,
    )
    print(f"正在上传 {apk_name}（{size:,} 字节）…")
    req = urllib.request.Request(
        upload["upload_url"],
        data=apk.read_bytes(),
        headers={
            "Content-Type": "application/octet-stream",
            "Content-Length": str(size),
        },
        method="PUT",
    )
    try:
        with urllib.request.urlopen(req, timeout=600) as resp:
            if resp.status not in (200, 201):
                raise RuntimeError(f"上传失败：HTTP {resp.status}")
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"上传失败：HTTP {exc.code} {exc.read().decode('utf-8', 'ignore')}") from exc

    api("POST", upload["verify_url"], token=token)
    print("附件上传确认完成")


def load_github_token() -> str | None:
    token = (os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN") or os.environ.get("GIT_PASSWORD") or "").strip()
    if token:
        return token
    hosts_file = Path(os.environ.get("GH_CONFIG_DIR", "~/.config/gh")).expanduser() / "hosts.yml"
    if hosts_file.exists():
        for line in hosts_file.read_text(encoding="utf-8").splitlines():
            match = re.match(r"^\s*oauth_token:\s*(\S+)\s*$", line)
            if match:
                return match.group(1)
    return None


def github_api(method: str, path: str, token: str, body: dict | None = None) -> dict | None:
    url = "https://api.github.com" + path
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {
        "Accept": "application/vnd.github+json",
        "Authorization": f"Bearer {token}",
        "User-Agent": "yayaji-release-publisher",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            raw = resp.read()
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", "ignore")
        raise RuntimeError(f"GitHub API {method} {path} 失败：HTTP {exc.code} {detail}") from exc
    return json.loads(raw) if raw else None


def sync_github_release_asset(apk: Path, version: str, token: str, apk_sha: str) -> None:
    """把同名 APK 附件同步到 GitHub 上同 Tag 的 Release（不存在则跳过）。"""
    tag = f"v{version}"
    repo = os.environ.get("GITHUB_REPO", "babydu/yayaji")
    try:
        release = github_api("GET", f"/repos/{repo}/releases/tags/{tag}", token)
    except RuntimeError as exc:
        if "HTTP 404" in str(exc):
            print(f"GitHub 上不存在 Release {tag}，跳过附件同步（请先推送 Tag 并在 GitHub 创建 Release）")
            return
        raise
    release_id = release["id"]
    assets = release.get("assets") or []
    existing = next((a for a in assets if a.get("name") == apk.name), None)
    if existing and existing.get("size") == apk.stat().st_size:
        print(f"GitHub Release {tag} 已有附件 {apk.name}，跳过同步")
        return
    if existing:
        github_api("DELETE", f"/repos/{repo}/releases/assets/{existing['id']}", token)

    upload_url = release["upload_url"].split("{", 1)[0] + f"?name={urllib.parse.quote(apk.name)}"
    req = urllib.request.Request(
        upload_url,
        data=apk.read_bytes(),
        headers={
            "Content-Type": "application/octet-stream",
            "Content-Length": str(apk.stat().st_size),
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=600) as resp:
            uploaded = json.loads(resp.read())
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"GitHub 附件上传失败：HTTP {exc.code} {exc.read().decode('utf-8', 'ignore')}") from exc
    if uploaded.get("sha256") and uploaded["sha256"] != apk_sha:
        sys.exit(f"GitHub 附件校验失败：SHA-256 {uploaded['sha256']} != {apk_sha}")
    print(f"已同步附件到 GitHub Release {tag}：{apk.name}")


def main() -> None:
    parser = argparse.ArgumentParser(description="发布已签名 APK 到 CNB Releases")
    parser.add_argument("--version", help="版本号（不带 v），默认从 pubspec.yaml 读取")
    parser.add_argument("--tag", help="Git tag，默认 v<version>")
    parser.add_argument("--apk", help="APK 路径，默认 dist/yayaji-<version>-arm64-v8a-release.apk")
    parser.add_argument("--repo", default=os.environ.get("CNB_REPO", DEFAULT_REPO), help="CNB 仓库 slug")
    parser.add_argument("--notes-file", help="Release 描述文件，默认自动生成（含大小与 SHA-256）")
    args = parser.parse_args()

    version = args.version
    if not version:
        pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
        match = re.search(r"^version:\s*([\w.\-]+)\+(\d+)\s*$", pubspec, re.M)
        if not match:
            sys.exit("无法从 pubspec.yaml 解析版本号，请通过 --version 指定")
        version = match.group(1)
    tag = args.tag or f"v{version}"
    apk = Path(args.apk) if args.apk else ROOT / "dist" / f"yayaji-{version}-arm64-v8a-release.apk"
    if not apk.is_file():
        sys.exit(f"找不到 APK：{apk}")
    if not apk.name.endswith(".apk"):
        sys.exit(f"附件必须是 .apk 文件：{apk}")

    token = load_token()
    sha = sha256_file(apk)
    if args.notes_file:
        body = Path(args.notes_file).read_text(encoding="utf-8")
    else:
        body = default_notes(tag, apk.name, apk.stat().st_size, sha, args.repo)

    release = ensure_release(args.repo, tag, f"芽芽记 {tag}", body, token)
    upload_asset(args.repo, release, apk, token)

    release = get_release(args.repo, tag, token)
    asset = next((a for a in (release.get("assets") or []) if a.get("name") == apk.name), None)
    if not asset:
        sys.exit(f"上传后 Release 中仍找不到附件 {apk.name}")
    if asset.get("size") != apk.stat().st_size or asset.get("hash_value") != sha:
        sys.exit(
            f"附件校验失败：远端 size={asset.get('size')} hash={asset.get('hash_value')}，"
            f"本地 size={apk.stat().st_size} hash={sha}"
        )

    download_url = f"{WEB_BASE}/{args.repo}/-/releases/download/{tag}/{apk.name}"
    print(f"Release 页面：{WEB_BASE}/{args.repo}/-/releases/tag/{tag}")
    print(f"下载地址：{download_url}")
    print(f"大小：{apk.stat().st_size} 字节")
    print(f"SHA-256：{sha}（与 CNB 附件记录一致）")

    if os.environ.get("SKIP_GITHUB_SYNC", "0") != "1":
        gh_token = load_github_token()
        if gh_token:
            sync_github_release_asset(apk, version, gh_token, sha)
        else:
            print("未找到 GitHub 令牌（GITHUB_TOKEN / GH_TOKEN / GIT_PASSWORD / ~/.config/gh/hosts.yml），跳过 GitHub Release 附件同步")


if __name__ == "__main__":
    main()
