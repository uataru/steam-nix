import io
import json
import os
from pathlib import Path
from unittest.mock import patch
import zipfile

from theme import API, ensure_theme

os.environ["XDG_DATA_HOME"] = str(Path.cwd() / "data")
os.environ["XDG_STATE_HOME"] = str(Path.cwd() / "state")
theme_id = "abcdefghijklmnopqrst"
themes = Path("data/Steam/millennium/themes")
target = themes / "Sample"
source = {"owner": "Example", "repo": "Sample"}
commit = "a" * 40
url = f"https://github.com/Example/Sample/archive/{commit}.zip"
skin = {"github": {"owner": "Example", "repo_name": "Sample"}}


def archive(name):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w") as out:
        out.writestr(f"Sample-{commit}/{name}", json.dumps(skin))
    return stream.getvalue()


def fetch(request, payload=None):
    if request == f"{API}/details/{theme_id}":
        return json.dumps({"skin_data": skin})
    if request == f"{API}/update":
        assert payload == source
        return json.dumps({"data": {"latestHash": commit, "download": url}})
    assert request == url
    return content


def failed(error):
    try:
        ensure_theme(theme_id)
    except error:
        return
    raise AssertionError("Unexpected install success")


with patch("theme.fetch", side_effect=OSError("offline")):
    failed(OSError)
    assert not target.exists()

with patch("theme.fetch", side_effect=fetch):
    content = archive("../skin.json")
    failed(ValueError)
    assert not target.exists()
    assert not list(themes.iterdir())

    content = archive("skin.json")
    assert ensure_theme(theme_id) == "Sample"
    metadata = target / "metadata.json"
    assert json.loads(metadata.read_bytes()) == {**source, "commit": commit}

with patch("theme.fetch", side_effect=AssertionError("unexpected network request")):
    metadata.write_text(json.dumps({**source, "commit": "b" * 40}))
    assert ensure_theme(theme_id) == "Sample"
    assert json.loads(metadata.read_bytes())["commit"] == "b" * 40
    target.rename("saved")
    assert ensure_theme(theme_id) is None
    target.symlink_to(Path("saved").resolve())
    failed(ValueError)
    assert target.is_symlink()
    target.unlink()
    target.mkdir()
    (target / "skin.json").write_text(
        '{"github":{"owner":"Other","repo_name":"Sample"}}'
    )
    failed(ValueError)
    assert not metadata.exists()

with patch("theme.fetch", side_effect=fetch):
    target.rename("conflict")
    cache = Path("state/steam-nix/themes") / f"{theme_id}.json"
    cache.unlink()
    assert ensure_theme(theme_id) == "Sample"
    assert json.loads(metadata.read_bytes()) == {**source, "commit": commit}
