"""Check that each Korean UI string has a matching English translation."""
from pathlib import Path
import json
import plistlib
import re
import subprocess

root = Path(__file__).resolve().parents[1]
catalog = root / "Resources/en.lproj/Localizable.strings"
translations = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", catalog]))
keys = set()
for file in (root / "Sources").glob("*.swift"):
    for value in re.findall(r'"([^"\n]*[가-힣][^"\n]*)"', file.read_text()):
        keys.add(value.replace(r"\n", "\n"))
keys.discard("한국어")  # Language names are always shown in their own language.
assert keys == translations.keys(), (keys - translations.keys(), translations.keys() - keys)
for key, value in translations.items():
    assert value.strip() and not re.search("[가-힣]", value), key
    assert key.count("%@") == value.count("%@"), key
    assert "%" not in value.replace("%@", ""), key
print(f"Checked {len(keys)} English translations")

# A single offline history serves both languages. Verify it before packaging.
notes = json.loads((root / "Resources/ReleaseNotes.json").read_text(encoding="utf-8"))
current = plistlib.loads((root / "Info.plist").read_bytes())["CFBundleShortVersionString"]
versions = [note["version"] for note in notes]
assert versions and versions[0] == current, f"Add release notes for {current} first"
assert all(re.fullmatch(r"\d+\.\d+\.\d+", version) for version in versions), versions
assert versions == sorted(set(versions), key=lambda v: tuple(map(int, v.split("."))), reverse=True), versions
for note in notes:
    for lang in ("ko", "en"):
        content = note[lang]
        assert isinstance(content["title"], str) and content["title"].strip(), note
        changes = content["changes"]
        assert isinstance(changes, list) and changes, note
        assert all(isinstance(line, str) and line.strip() for line in changes), note
    assert len(note["ko"]["changes"]) == len(note["en"]["changes"]), note["version"]
print(f"Checked bilingual release notes for {len(versions)} versions ({versions[-1]} to {current})")
