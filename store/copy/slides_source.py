#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Screenshot texts (Japanese + English) in display order. Writes the "slides" part of copy/ja.json and copy/en.json.
1 key art / 2 drawing / 3 race / 4 rides / 5 stages & gimmicks / 6 daily course & ranking.
<br> marks the preferred line break in Japanese headlines; <em> is the red highlight (one per headline)."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))

JA = [
    {"h1": "指で<em>道</em>を描け！", "h2": "止まらない棒人間を、ゴールへ導こう"},
    {"h1": "描いた線が<br><em>すぐ道</em>になる！", "h2": "トゲのすき間に、道を通せ", "tag1": "ギリギリ！"},
    {"h1": "ライバルを<br><em>ぶち抜け</em>！", "h2": "EXステージは、赤い棒人間とのレース", "tag1": "抜かせ！"},
    {"h1": "乗って跳んで<br>走り方<em>5種類</em>", "h2": "ステージごとに乗り物が変わる", "f": ["歩き", "走り", "ホッピング", "自転車", "車"]},
    {"h1": "全<em>80</em>ステージ<br>ギミック10種", "h2": "暗闇、氷、消える線、低重力…", "g": ["暗闇", "氷の線", "重力強め", "低重力"]},
    {"h1": "毎日コースで<br><em>世界一</em>を狙え！", "h2": "朝5時に、全員同じ新コース", "rank": "世界ランキング", "tabs": ["今日", "歴代"],
     "rows": [["ねこまる", 2840], ["そらまめ", 2512], ["あなた", 2290], ["ハル", 1975]]},
]
EN = [
    {"h1": "Draw the <em>road</em>!", "h2": "Guide a non-stop stick figure to the goal"},
    {"h1": "Your line becomes <em>the road</em>!", "h2": "Thread it through the spikes", "tag1": "Close one!"},
    {"h1": "<em>Overtake</em> your rival!", "h2": "EX stages are races against the red runner", "tag1": "Pass it!"},
    {"h1": "Walk, hop, bike, drive: <em>5 rides</em>", "h2": "Each stage changes your ride", "f": ["Walk", "Run", "Pogo", "Bike", "Car"]},
    {"h1": "<em>80</em> stages, 10 wild gimmicks", "h2": "Darkness, ice, fading lines, low gravity…", "g": ["Darkness", "Ice lines", "Heavy gravity", "Low gravity"]},
    {"h1": "New course daily: <em>top the world!</em>", "h2": "Everyone gets the same course each day", "rank": "World ranking", "tabs": ["Today", "All time"],
     "rows": [["Milo", 2840], ["Sora", 2512], ["You", 2290], ["Juno", 1975]]},
]
for lang, slides in (("ja", JA), ("en", EN)):
    p = os.path.join(here, lang + ".json")
    c = json.load(open(p, encoding="utf-8"))
    c["slides"] = slides
    json.dump(c, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("slides written")
