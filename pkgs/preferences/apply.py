"""Merge declared preferences into writable Steam files before launch."""

import argparse
import json
import os
import stat
import sys
import tempfile
from pathlib import Path

import vdf
from theme import ensure_theme


def replace(path, before, after):
    if path.is_symlink() or (path.read_bytes() if path.exists() else None) != before:
        raise ValueError(f"Refusing to overwrite changed file or symlink: {path}")
    path.parent.mkdir(parents=True, exist_ok=True)
    if before is not None:
        with tempfile.NamedTemporaryFile(
            dir=path.parent, prefix=path.name + ".", suffix=".bak", delete=False
        ) as backup:
            backup.write(before)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as out:
        pending = Path(out.name)
        try:
            if before is not None:
                os.fchmod(out.fileno(), stat.S_IMODE(path.stat().st_mode))
            out.write(after)
            out.close()
            pending.replace(path)
        finally:
            pending.unlink(missing_ok=True)


def merge(target, values):
    changed = False
    for name, value in values.items():
        key = name
        if isinstance(target, vdf.VDFDict):
            matches = [k for k in target if k.casefold() == name.casefold()]
            if len(matches) > 1:
                raise ValueError(f"Ambiguous Steam field: {name}")
            if matches:
                key = matches[0]
        if isinstance(value, dict):
            if key not in target:
                target[key] = type(target)()
                changed = True
            if not isinstance(target[key], dict):
                raise ValueError(f"Expected a section at {name}")
            changed |= merge(target[key], value)
        elif (
            key not in target
            or type(target[key]) is not type(value)
            or target[key] != value
        ):
            if isinstance(target.get(key), dict):
                raise ValueError(f"Expected a value at {name}")
            if isinstance(target, vdf.VDFDict) and key in target:
                target[(0, key)] = value
            else:
                target[key] = value
            changed = True
    return changed


def apply_steam(prefs):
    data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    steam = Path.home() / ".steam/steam"
    userdata = (steam if steam.is_dir() else data / "Steam") / "userdata"
    files = [
        path
        for path in userdata.glob("*/config/localconfig.vdf")
        if path.parents[1].name.isdecimal()
        and (not prefs["account"] or path.parents[1].name == prefs["account"])
    ]
    if not files:
        if prefs["account"]:
            print(
                "No localconfig.vdf for the selected Steam account. Sign in once or check programs.steam.preferences.account.",
                file=sys.stderr,
            )
        return
    if len(files) > 1:
        print(
            "Set programs.steam.preferences.account to select a Steam account.",
            file=sys.stderr,
        )
        return
    path = files[0]
    before = path.read_bytes()
    doc = vdf.loads(
        before.decode("utf-8-sig"), mapper=vdf.VDFDict, merge_duplicate_keys=False
    )
    root = "UserLocalConfigStore"
    if not any(key.casefold() == root.casefold() for key in doc):
        raise ValueError("Missing UserLocalConfigStore")
    if merge(doc, {root: prefs["steam"]}):
        encoding = "utf-8-sig" if before.startswith(b"\xef\xbb\xbf") else "utf-8"
        replace(path, before, vdf.dumps(doc, pretty=True).encode(encoding))


def millennium_settings(prefs):
    general = {"checkForMillenniumUpdates": False}
    settings = {"general": general}
    if prefs["theme"]:
        general["checkForPluginAndThemeUpdates"] = True
    merge(settings, prefs.get("settings", {}))
    if prefs["theme"]:
        try:
            name = ensure_theme(prefs["theme"])
        except Exception as error:
            print(f"Cannot prepare Millennium theme: {error}", file=sys.stderr)
            return settings
        if name:
            themes = {"activeTheme": name}
            if prefs["conditions"]:
                themes["conditions"] = {name: prefs["conditions"]}
            merge(settings, {"themes": themes})
    return settings


def config_home():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")


def apply_millennium(prefs):
    path = config_home() / "millennium/config.json"
    before = path.read_bytes() if path.exists() else None
    doc = json.loads(before) if before is not None else {}
    if merge(doc, millennium_settings(prefs["millennium"])):
        replace(
            path,
            before,
            (json.dumps(doc, indent=2, ensure_ascii=False) + "\n").encode(),
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--steam-only",
        action="store_true",
        help="Skip Millennium settings and theme installation.",
    )
    args = parser.parse_args()
    preset = config_home() / "steam-nix/preferences.json"
    try:
        prefs = json.loads(preset.read_bytes())
        if not isinstance(prefs, dict):
            raise ValueError("Expected an object")
    except (OSError, ValueError) as error:
        print(f"Cannot read {preset}: {error}", file=sys.stderr)
        return 1
    if args.steam_only:
        prefs.pop("millennium", None)
    status = 0
    for name, apply in (("steam", apply_steam), ("millennium", apply_millennium)):
        if not prefs.get(name):
            continue
        try:
            apply(prefs)
        except Exception as error:
            print(
                f"Cannot apply {name.capitalize()} settings: {error}", file=sys.stderr
            )
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
