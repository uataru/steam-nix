"""Check the generated Pages artifact and parse every option example."""

from html.parser import HTMLParser
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET


class Reference(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()
        self.articles = []
        self.targets = []
        self.examples = {}
        self.current = None
        self.code = False

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if "id" in attrs:
            assert attrs["id"] not in self.ids, attrs["id"]
            self.ids.add(attrs["id"])
        if tag == "a" and attrs["href"].startswith("#"):
            self.targets.append(attrs["href"][1:])
        if tag == "article":
            self.current = attrs["id"]
            self.articles.append(self.current)
        if tag == "pre" and self.current:
            self.code = True
            self.examples[self.current] = ""

    def handle_data(self, data):
        if self.code:
            self.examples[self.current] += data

    def handle_endtag(self, tag):
        if tag == "pre":
            self.code = False
        if tag == "article":
            self.current = None


site = Path(sys.argv[1])
reference = Reference()
reference.feed((site / "index.html").read_text())
assert "programs.steam.enable" in reference.articles
assert "programs.millennium.theme" in reference.articles
assert set(reference.targets) <= reference.ids
assert reference.articles == list(reference.examples)
for name, example in reference.examples.items():
    assert reference.targets.count(name) == 2, name
    assert example.startswith((name + " ", name + ".")), name
    subprocess.run(
        [
            "nix-instantiate",
            "--store",
            "dummy://",
            "--parse",
            "--expr",
            "{" + example + "}",
        ],
        check=True,
        stdout=subprocess.DEVNULL,
    )
assert 'href="/steam-nix/"' in (site / "404.html").read_text()
assert (
    ET.parse(site / "sitemap.xml").findtext(".//{*}loc")
    == "https://uataru.github.io/steam-nix/"
)
