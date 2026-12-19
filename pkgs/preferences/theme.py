"""Install a Steam Homebrew theme once and leave updates to Millennium."""

import io
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

API = "https://steambrew.app/api/v2"


def fetch(url, payload=None):
    command = [
        "curl",
        "--disable",
        "--fail",
        "--silent",
        "--show-error",
        "--location",
        "--proto",
        "=https",
        "--max-time",
        "20",
        "--connect-timeout",
        "5",
        "--max-filesize",
        "67108864",
    ]
    if payload is not None:
        command.extend(["--json", json.dumps(payload)])
    return subprocess.check_output([*command, url])


def resolve(theme_id, cache):
    if cache.exists():
        source = json.loads(cache.read_bytes())
    else:
        info = json.loads(fetch(f"{API}/details/{theme_id}"))
        github = info["skin_data"]["github"]
        source = {"owner": github["owner"], "repo": github["repo_name"]}
    for key in ("owner", "repo"):
        name = source[key]
        if not re.fullmatch(r"[a-zA-Z0-9._-]+", name) or name in (".", ".."):
            raise ValueError(f"Invalid GitHub {key}")
    return source


def verify_theme(path, source):
    if path.is_symlink():
        raise ValueError(f"Cannot manage a linked theme: {path}")
    github = json.loads((path / "skin.json").read_bytes())["github"]
    if github["owner"] != source["owner"] or github["repo_name"] != source["repo"]:
        raise ValueError(f"Unexpected theme in {path}")


def install(target, source):
    release = json.loads(fetch(f"{API}/update", source))["data"]
    commit = release["latestHash"]
    if not re.fullmatch("[0-9a-f]{40}", commit):
        raise ValueError("Invalid theme commit")
    url = f"https://github.com/{source['owner']}/{source['repo']}/archive/{commit}.zip"
    if release["download"] != url:
        raise ValueError("Theme download does not match the advertised revision")

    target.parent.mkdir(parents=True, exist_ok=True)
    with (
        zipfile.ZipFile(io.BytesIO(fetch(url))) as archive,
        tempfile.TemporaryDirectory(dir=target.parent) as tmp,
    ):
        if sum(item.file_size for item in archive.infolist()) > 256 * 1024 * 1024:
            raise ValueError("Theme archive is too large")
        root = f"{source['repo']}-{commit}"
        for item in archive.infolist():
            if (
                not item.filename.startswith(root + "/")
                or ".." in Path(item.filename).parts
            ):
                raise ValueError("Unexpected theme archive layout")
        archive.extractall(tmp)
        theme = Path(tmp) / root
        verify_theme(theme, source)
        (theme / "metadata.json").write_text(json.dumps({**source, "commit": commit}))
        theme.rename(target)


def ensure_theme(theme_id):
    if not re.fullmatch("[a-zA-Z0-9_-]{20}", theme_id):
        raise ValueError("Invalid theme ID")
    data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    cache = state / "steam-nix/themes" / f"{theme_id}.json"
    source = resolve(theme_id, cache)
    target = data / "Steam/millennium/themes" / source["repo"]
    if target.exists() or target.is_symlink():
        verify_theme(target, source)
    elif cache.exists():
        return None
    else:
        install(target, source)
    if not cache.exists():
        cache.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(
            dir=cache.parent, mode="w", delete=False
        ) as out:
            json.dump(source, out)
        Path(out.name).replace(cache)
    return source["repo"]
