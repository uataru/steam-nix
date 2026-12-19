import json
import os
from pathlib import Path
import subprocess
import sys
import vdf

home = Path.cwd()
os.environ.update(
    HOME=str(home),
    XDG_CONFIG_HOME=str(home / "config"),
    XDG_STATE_HOME=str(home / "state"),
    XDG_DATA_HOME=str(home / "data"),
)
preset = home / "config/steam-nix/preferences.json"
preset.parent.mkdir(parents=True)
preset.write_bytes(Path(sys.argv[1]).read_bytes())
millennium = home / "config/millennium/config.json"
userdata = home / "data/Steam/userdata"
first = userdata / "123/config/localconfig.vdf"
second = userdata / "456/config/localconfig.vdf"


def apply(*args):
    subprocess.run(["apply-steam-preferences", *args], check=True)


theme = home / "data/Steam/millennium/themes/Steam"
cache = home / "state/steam-nix/themes/abcdefghijklmnopqrst.json"
theme.mkdir(parents=True)
cache.parent.mkdir(parents=True)
cache.write_text('{"owner":"Example","repo":"Steam"}')
(theme / "skin.json").write_text('{"github":{"owner":"Example","repo_name":"Steam"}}')
apply()
assert not userdata.exists()
assert json.loads(millennium.read_bytes())["themes"]["activeTheme"] == "Steam"
millennium.write_text(
    '{"themes":{"conditions":{"Steam":{"Color":"green"}}},"plugins":{"enabledPlugins":["example"]}}'
)
original = b""""UserLocalConfigStore"
{
  "System"
  {
    "InGameOverlayShortcutKey" "KEY_F1"
    "Other" "keep"
  }
  "Duplicate" "one"
  "Duplicate" "two"
  "Apps"
  {
    "730"
    {
      "LaunchOptions" "-novid"
    }
  }
}
"""
for path in [first, second]:
    path.parent.mkdir(parents=True)
    path.write_bytes(original)

apply()
assert first.read_bytes() == second.read_bytes() == original
config = json.loads(millennium.read_bytes())
assert config["general"]["checkForMillenniumUpdates"] is False
assert config["general"]["checkForPluginAndThemeUpdates"] is True
assert config["plugins"]["enabledPlugins"] == ["first", "second"]
assert config["misc"] == {"hasShownWelcomeModal": True, "optional": None}
assert config["themes"]["conditions"]["Steam"] == {
    "Color": "green",
    "Custom": "blue",
    "News button": "yes",
}

prefs = json.loads(preset.read_bytes())
prefs["account"] = "123"
preset.write_text(json.dumps(prefs))
apply()
doc = vdf.loads(first.read_text(), mapper=vdf.VDFDict, merge_duplicate_keys=False)[
    "UserLocalConfigStore"
]
assert doc["System"]["InGameOverlayShortcutKey"] == "Alt\tKEY_O"
assert doc["System"]["InGameOverlayScreenshotHotKey"] == "Alt\tKEY_S"
assert doc["System"]["InGameOverlayShowFPSHotKey"] == "Alt\tKEY_F"
assert doc["System"]["InGameOverlayShowFPSDetailLevel"] == "3"
assert doc["news"]["NotifyAvailableGames"] == "0"
assert (
    doc["Software"]["Valve"]["Steam"]["apps"]["730"]["LaunchOptions"]
    == "-novid -console"
)
assert doc["Apps"]["730"]["Number"] == "42"
assert doc["Custom"]["Disabled"] == "0"
assert doc["Custom"]["Text"] == "日本語"
assert doc["System"]["CustomField"] == "1"
assert doc["System"]["Other"] == "keep"
assert doc["Apps"]["730"]["LaunchOptions"] == "-novid"
assert doc[(1, "Duplicate")] == "two"
assert second.read_bytes() == original
backups = list(first.parent.glob("*.bak"))
assert len(backups) == 1 and backups[0].read_bytes() == original
apply()
assert list(first.parent.glob("*.bak")) == backups
prefs["steam"] = {"duplicate": "unwanted"}
preset.write_text(json.dumps(prefs))
before = first.read_bytes()
assert subprocess.run(["apply-steam-preferences"]).returncode != 0
assert first.read_bytes() == before
prefs["steam"] = {"System": {"Other": "changed"}}
preset.write_text(json.dumps(prefs))


def expect_failure(*names):
    result = subprocess.run(["apply-steam-preferences"], capture_output=True, text=True)
    assert result.returncode == 1
    for name in names:
        assert f"Cannot apply {name} settings:" in result.stderr


millennium.write_bytes(b"{")
expect_failure("Millennium")
assert millennium.read_bytes() == b"{"
assert (
    vdf.loads(first.read_text())["UserLocalConfigStore"]["System"]["Other"] == "changed"
)

first.write_bytes(b"\xff")
millennium.write_text("{}")
expect_failure("Steam")
assert first.read_bytes() == b"\xff"
assert json.loads(millennium.read_bytes())["themes"]["activeTheme"] == "Steam"

millennium.write_bytes(b"{")
expect_failure("Steam", "Millennium")
assert first.read_bytes() == b"\xff" and millennium.read_bytes() == b"{"

first.write_bytes(original)
apply("--steam-only")
assert millennium.read_bytes() == b"{"
assert (
    vdf.loads(first.read_text())["UserLocalConfigStore"]["System"]["Other"] == "changed"
)

prefs["millennium"] = {}
preset.write_text(json.dumps(prefs))
first.write_bytes(original)
apply()
assert millennium.read_bytes() == b"{"
assert (
    vdf.loads(first.read_text())["UserLocalConfigStore"]["System"]["Other"] == "changed"
)
prefs["account"] = "999"
preset.write_text(json.dumps(prefs))
before = first.read_bytes()
apply()
assert first.read_bytes() == before and second.read_bytes() == original
prefs["account"] = "123"
preset.write_text(json.dumps(prefs))
first.unlink()
first.symlink_to(second)
result = subprocess.run(["apply-steam-preferences"])
assert result.returncode != 0 and second.read_bytes() == original

prefs["steam"] = {}
prefs["millennium"] = {
    "theme": None,
    "settings": {"misc": {"hasShownWelcomeModal": True}},
}
preset.write_text(json.dumps(prefs))
millennium.unlink()
apply()
assert json.loads(millennium.read_bytes()) == {
    "general": {"checkForMillenniumUpdates": False},
    "misc": {"hasShownWelcomeModal": True},
}
assert first.is_symlink() and second.read_bytes() == original
