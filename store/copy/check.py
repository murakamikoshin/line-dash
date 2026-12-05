#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""check.py <lang> ...: validates store/copy/<lang>.json against en.json.
Same structure as en.json; App Store limits: name <= 30, subtitle <= 30, promo <= 170, description <= 4000,
keywords <= 100 characters, comma separated, no spaces after commas, no words from the app name.
Headlines: exactly one <em>…</em> in each h1, no other HTML except <br>."""
import json, os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
en = json.load(open(os.path.join(here, "en.json"), encoding="utf-8"))
bad = 0

def fail(lang, msg):
    global bad
    bad += 1
    print(lang, msg)

for lang in sys.argv[1:]:
    try:
        c = json.load(open(os.path.join(here, lang + ".json"), encoding="utf-8"))
    except Exception as e:
        fail(lang, f"cannot read: {e}"); continue
    if len(c.get("slides", [])) != len(en["slides"]):
        fail(lang, "slides count"); continue
    for i, (s, e) in enumerate(zip(c["slides"], en["slides"])):
        for k, v in e.items():
            if k not in s:
                fail(lang, f"slide {i+1} missing {k}"); continue
            if isinstance(v, list) and (not isinstance(s[k], list) or len(s[k]) != len(v)):
                fail(lang, f"slide {i+1} {k} must be a list of {len(v)}")
        h1 = s.get("h1", "")
        if h1.count("<em>") != 1 or h1.count("</em>") != 1:
            fail(lang, f"slide {i+1} h1 needs exactly one <em>…</em>: {h1}")
        for k in ("h1", "h2", "tag1", "badge"):
            if k in s and re.search(r"<(?!/?em>|br>)", s[k]):
                fail(lang, f"slide {i+1} {k} has HTML other than em/br")
    m = c.get("meta", {})
    for k, lim in (("name", 30), ("subtitle", 30), ("promo", 170), ("description", 4000), ("keywords", 100)):
        v = m.get(k)
        if not isinstance(v, str) or not v.strip():
            fail(lang, f"meta.{k} missing"); continue
        if len(v) > lim:
            fail(lang, f"meta.{k} is {len(v)} > {lim}")
    kw = m.get("keywords", "")
    if ", " in kw or kw.startswith(",") or kw.endswith(","):
        fail(lang, "keywords: use commas without spaces")
    name_words = {w.lower() for w in re.split(r"\W+", m.get("name", "")) if w}
    dup = [w for w in kw.split(",") if w.lower() in name_words]
    if dup:
        fail(lang, f"keywords repeat words from the app name: {dup}")
print("OK" if bad == 0 else f"{bad} problem(s)")
sys.exit(1 if bad else 0)
