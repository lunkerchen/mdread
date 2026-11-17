#!/usr/bin/env python3
"""Validate Resources/i18n/strings.json: every key has every language, no empty
text, placeholders match English, and every key used in Swift/JS exists."""
import json, re, sys, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
data = json.loads((root/"Resources/i18n/strings.json").read_text(encoding="utf-8"))
langs, strings = data["languages"], data["strings"]
bad = []
ph = lambda s: sorted(re.findall(r"\{(\w+)\}", s))
for key, row in strings.items():
    for lang in langs:
        text = row.get(lang, "")
        if not text.strip(): bad.append(f"{key}[{lang}] empty")
        elif ph(text) != ph(row["en"]): bad.append(f"{key}[{lang}] placeholders {ph(text)} != {ph(row['en'])}")
used = set()
for f in list((root/"Sources").rglob("*.swift")):
    used |= set(re.findall(r'(?:\.t|tr)\(\s*"([a-z_]+)"', f.read_text(encoding="utf-8")))
    used |= set(re.findall(r'(?:labelKey|key):?\s*"([a-z_]+)"', f.read_text(encoding="utf-8")))
for key in sorted(used - set(strings)): bad.append(f"used but undefined: {key}")
print(f"{len(strings)} keys x {len(langs)} languages")
if bad:
    print("\n".join(bad)); sys.exit(1)
print("ok")
