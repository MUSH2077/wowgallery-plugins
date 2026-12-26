"""Validate the bilingual landing pages and select the required CI checks."""

import hashlib
import os
from pathlib import Path
import re
import subprocess
from urllib.parse import unquote, urlsplit

PAGES = {"README.md", "README.en.md"}
WORKFLOW = ".github/workflows/verify.yml"
CHECK = ".github/check_readmes.py"


def git(*args):
    return subprocess.check_output(["git", *args])


def changed_paths():
    # A pull request runs against the synthetic merge. Never use a truncated
    # files API, a PR title, or just the most recent commit of a multi-push.
    base = os.environ.get("BASE_SHA", "")
    event = os.environ.get("GITHUB_EVENT_NAME")
    ref = os.environ.get("GITHUB_REF", "")
    if not ((event == "push" and ref == "refs/heads/main") or
            (event == "pull_request" and re.fullmatch(r"refs/pull/\d+/merge", ref))):
        return set()
    if not re.fullmatch(r"[a-f0-9]{40}", base):
        return set()
    parent = git("log", "-1", "--format=%P").decode().split()
    if not parent or parent[0] != base:
        return set()
    raw = git("diff", "--name-only", "-z", "--no-renames", base, "HEAD", "--")
    return {os.fsdecode(name) for name in raw.split(b"\0") if name}


def review_scope(paths):
    if paths and paths <= PAGES:
        return "readme"
    # Only the initial installation of these exact checks, on top of the
    # reviewed parent, can reuse its build. Later CI edits require full CI.
    if (os.environ.get("BASE_SHA") == "6c4b8a0d2abd678e924dfa19f9032669020ec889"
            and paths == PAGES | {WORKFLOW, CHECK}):
        expected = "e4afe348e7330f5c765be72e346aad3051ebe9a43aa930fa8fe7a837ac4de6d4"
        workflow = git("show", "HEAD:" + WORKFLOW)
        script = git("show", "HEAD:" + CHECK)
        payload = workflow + b"\0" + script.replace(expected.encode(), b"PIN_DIGEST")
        if hashlib.sha256(payload).hexdigest() == expected:
            return "install-readme-checks"
    return "full"


def validate():
    for page in sorted(PAGES):
        path = Path(page)
        if not path.is_file() or path.is_symlink():
            raise ValueError(f"Missing regular file {page}")
        text = path.read_text(encoding="utf-8")
        if ("WowGallery" not in text or text.count("```") % 2 or
                re.search(r"^(<<<<<<<|=======|>>>>>>>)", text, re.M)):
            raise ValueError(f"Invalid Markdown in {page}")
        targets = re.findall(r'\]\(([^)\n]*)\)|(?:href|src)="([^"]*)"', text)
        links = {a or b for a, b in targets}
        if not (PAGES - {page}) <= links:
            raise ValueError(f"Missing language switch in {page}")
        releases = "https://github.com/MUSH2077/wowgallery-app/releases"
        if releases + "/latest" not in links or any(
                link.startswith(releases + "/") and link != releases + "/latest" for link in links):
            raise ValueError(f"Use the latest stable release page for downloads in {page}")
        if "https://github.com/MUSH2077/wowgallery-plugin-repo" not in links:
            raise ValueError(f"Missing signed catalog link in {page}")
        for link in links:
            url = urlsplit(link)
            if url.scheme == "https" and url.hostname and not url.username:
                continue
            if link.startswith("#"):
                continue
            relative = unquote(url.path)
            if (url.scheme or url.netloc or not relative or relative.startswith("/")
                    or "\\" in relative or ".." in Path(relative).parts
                    or not Path(relative).resolve().is_relative_to(Path.cwd())
                    or not Path(relative).exists()):
                raise ValueError(f"Invalid link in {page}: {link!r}")


if __name__ == "__main__":
    paths = changed_paths()
    scope = review_scope(paths)
    validate()
    if paths & PAGES or scope != "full":
        git("diff", "--check", os.environ["BASE_SHA"], "HEAD", "--", *sorted(PAGES))
    print("Verification scope:", scope)
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
        print('full=' + ('true' if scope == 'full' else 'false'), file=output)
