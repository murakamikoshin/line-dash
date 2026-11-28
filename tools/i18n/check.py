#!/usr/bin/env python3
"""check.py <lang> [<lang> ...]: validates tools/i18n/<lang>.json against source.json.
Every key must be present, non-empty, and keep the same format arguments as the English text
(%lld / %@ — positional forms like %1$lld count as the same argument)."""
import json, os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
src = json.load(open(os.path.join(here, "source.json"), encoding="utf-8"))
ARG = re.compile(r"%(?:(\d+)\$)?(lld|@)")

def args(s):
    found = ARG.findall(s)
    seq, out = 0, []
    for pos, kind in found:
        if pos:
            out.append((int(pos), kind))
        else:
            seq += 1
            out.append((seq, kind))
    return sorted(out)

bad = 0
for lang in sys.argv[1:]:
    p = os.path.join(here, lang + ".json")
    try:
        tr = json.load(open(p, encoding="utf-8"))
    except Exception as e:
        print(lang, "cannot read:", e); bad += 1; continue
    for e in src:
        k = e["key"]
        v = tr.get(k)
        if not isinstance(v, str) or not v.strip():
            print(lang, "MISSING", repr(k)); bad += 1; continue
        if args(v) != args(e["en"]):
            print(lang, "ARGS", repr(k), "->", repr(v)); bad += 1
        if re.search(r"%(?!(\d+\$)?(lld|@))", v.replace("%%", "")):
            print(lang, "STRAY %", repr(k), "->", repr(v)); bad += 1
    extra = set(tr) - {e["key"] for e in src}
    if extra:
        print(lang, "extra keys ignored:", len(extra))
print("OK" if bad == 0 else f"{bad} problem(s)")
sys.exit(1 if bad else 0)
