"""Check that each Korean UI string has a matching English translation."""
from pathlib import Path
import json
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
