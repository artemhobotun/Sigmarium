"""Local checks for the command-line tools that CodexBar reads quotas through.

Each check returns None when the tool works, or a short reason. Paths start with ~ so
terminal output never shows the home folder name.
"""
import os
from pathlib import Path
import re
import shutil
import subprocess

AGY_MINIMUM = (1, 5, 22)
EXTRA_PATH = ("/opt/homebrew/bin", "/usr/local/bin")


def search_path(home):
    parts = os.environ.get("PATH", "").split(":") + list(EXTRA_PATH) + [str(home / ".local/bin")]
    return ":".join(dict.fromkeys(part for part in parts if part))


def shorten(path, home):
    text, prefix = str(path), str(home)
    return "~" + text[len(prefix):] if text == prefix or text.startswith(prefix + "/") else text


def broken_links(name, home):
    """Entries named NAME on the search path that are symbolic links to a missing file."""
    found = []
    for folder in search_path(home).split(":"):
        entry = Path(folder) / name
        if entry.is_symlink() and not entry.exists():
            found.append(entry)
    return found


def claude_cli(home=None):
    home = home or Path.home()
    if shutil.which("claude", path=search_path(home)):
        return None
    broken = broken_links("claude", home)
    if broken:
        return f"{shorten(broken[0], home)} points to a Claude Code version that no longer exists"
    return "the claude command was not found"


def agy_version(cli):
    try:
        result = subprocess.run([cli, "--version"], stdin=subprocess.DEVNULL, capture_output=True,
                                text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return None
    match = re.search(r"(\d+)\.(\d+)\.(\d+)", result.stdout + result.stderr)
    return tuple(int(part) for part in match.groups()) if match else None


def antigravity_cli(home=None, version=agy_version):
    home = home or Path.home()
    cli = shutil.which("agy", path=search_path(home))
    if not cli:
        if broken_links("agy", home):
            return f"{shorten(broken_links('agy', home)[0], home)} points to an Antigravity CLI that no longer exists"
        return "Antigravity CLI (agy) was not found"
    found = version(cli)
    if found and found < AGY_MINIMUM:
        return "Antigravity CLI " + ".".join(map(str, found)) + " is older than 1.5.22"
    return None
