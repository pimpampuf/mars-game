"""Gibt der Spieldaten-Datei des Web-Exports einen Namen pro Bau.

Safari behält Dateien von GitHub Pages rund 10 Minuten im Zwischenspeicher. Mit
neuem Namen lädt es nach einem Update sicher die neuen Spieldaten.
Aufruf: python3 tools/stamp_web_build.py build/web <Version>-<Baunummer>
"""
import json
import pathlib
import re
import sys

folder, version = pathlib.Path(sys.argv[1]), sys.argv[2]
page = folder / "index.html"
html = page.read_text(encoding="utf-8")
match = re.search(r"GODOT_CONFIG = (\{.*\});", html)
if not match:
    sys.exit("GODOT_CONFIG nicht in index.html gefunden")

config = json.loads(match.group(1))
name = f"index-{version}.pck"
(folder / "index.pck").rename(folder / name)
config["mainPack"] = name
config["fileSizes"][name] = config["fileSizes"].pop("index.pck")
page.write_text(
    html[: match.start(1)] + json.dumps(config, separators=(",", ":")) + html[match.end(1) :],
    encoding="utf-8",
)
print(f"Spieldaten heißen jetzt {name}")
