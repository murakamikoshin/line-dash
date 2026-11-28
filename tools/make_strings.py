#!/usr/bin/env python3
"""Writes App/LineDash/Localizable.xcstrings (Japanese source, English translations).
Add a line to T whenever a new on-screen string is added. Keys are the Japanese text as written in Swift
(interpolations become %lld for integers and %@ for strings)."""
import json, os

T = {
    "+インク": "+Ink", "50kg": "50kg", "EX%lld": "EX%lld", "EXパック": "EX Pack", "EXステージ": "EX Stages",
    "EX全部クリア！": "All EX stages cleared!", "RACE": "RACE", "%@ 秒": "%@ s", "%lldm": "%lldm", "%lld m": "%lld m",
    "車": "Car", "オフ": "Off", "オン": "On", "加速": "Speed-up", "振動": "Vibration", "暗闇": "Darkness", "歩き": "Walk",
    "設定": "Settings", "走り": "Run", "あと %lld m": "%lld m to go", "もどる": "Back", "やめる": "Quit", "インク": "Ink",
    "低重力": "Low gravity", "氷の線": "Ice lines", "準備中": "Coming soon", "自転車": "Bike",
    "ベスト %lld m　/　%@で終了": "Best %lld m  /  ended in %@",
    "クリア %lld / %lld　/　エンドレス最高 %lld m": "Cleared %lld / %lld  /  Endless best %lld m",
    "ゴンッ!": "BONK!", "みんなで": "Together", "もう一回": "Retry", "クリア！": "Clear!", "ショップ": "Shop",
    "スタート": "Start", "動くトゲ": "Moving spikes", "描けない": "No drawing", "時間切れ": "Time up",
    "消える線": "Fading lines", "狭い通路": "Narrow tunnel", "落ちた…": "Fell…", "重力強め": "Heavy gravity",
    "ステージ%lld": "Stage %lld", "エンドレス": "Endless", "キャラの色": "Runner color", "タイトルへ": "Title",
    "ホッピング": "Pogo", "壁に激突…": "Hit a wall…", "大ジャンプ": "Big jumps", "広告を消す": "Remove ads",
    "復活する（1回だけ）": "Revive (once)", "インク少なめ": "Less ink", "ステージ選択": "Stages",
    "今日のコース %lld/%lld（朝5時に変わる）　今日のベスト %lld m　/　歴代 %lld m":
        "Today's course %2$lld/%1$lld (changes daily at 5:00 JST)  Today's best %3$lld m  /  All-time %4$lld m",
    "ステージ選択へ": "Play stages", "なぞってラン": "Nazotte Run", "奈落に落ちた…": "Fell into the abyss…",
    "次のステージへ": "Next stage", "トゲに刺さった…": "Hit a spike…", "自己ベスト更新！": "New best!",
    "トゲの谷に落ちた…": "Fell into the spike pit…", "全ステージクリア！": "All stages cleared!",
    "天井のトゲに刺さった…": "Hit the spiked ceiling…", "赤い棒人間に先を越された…": "The red runner got there first…",
    "なぞるとスタート。指は離してもOK": "Draw to start. You can lift your finger.",
    "（復活あり：タイムは記録されない）": " (revived: time not recorded)",
    "音を消す": "Mute", "音を出す": "Sound on", "1〜30": "1–30", "31〜60": "31–60",
    "横にスクロールすると31〜60": "Swipe for 31–60",
    "クリアすると次のステージが開く。黄色はクリア済み": "Clear a stage to open the next. Yellow = cleared.",
    "世界ランキング": "World ranking", "今日": "Today", "歴代": "All time", "読み込み中…": "Loading…",
    "ランキングは Game Center にサインインすると見られる": "Sign in to Game Center to see the ranking.",
    "ランキングを読み込めなかった": "Couldn't load the ranking.", "今日はまだ誰も登録してない": "No scores today yet.",
    "まだ誰も登録してない": "No scores yet.", "あなたは %lld位 / %lld人": "You: #%lld of %lld", "%lld. %@": "%lld. %@",
    "今日のコース": "Today's course", "エンドレスのコースが新しくなった。今日の1位をねらおう": "A new endless course is out. Go for today's #1!",
    "フォント：Zen Maru Gothic（SIL Open Font License 1.1）": "Font: Zen Maru Gothic (SIL Open Font License 1.1)",
    "くろ": "Black", "あお": "Blue", "みどり": "Green", "むらさき": "Purple", "オレンジ": "Orange", "ピンク": "Pink",
}

here = os.path.dirname(os.path.abspath(__file__))
app = os.path.join(here, "..", "App", "LineDash")
# other languages: tools/i18n/<lang>.json (key -> text), checked by tools/i18n/check.py
langs = {"en": T}
for fn in sorted(os.listdir(os.path.join(here, "i18n"))):
    if fn.endswith(".json") and fn != "source.json":
        langs[fn[:-5]] = json.load(open(os.path.join(here, "i18n", fn), encoding="utf-8"))
strings = {}
for k in sorted(T):
    loc = {}
    for lang, tr in langs.items():
        if k in tr:
            loc[lang] = {"stringUnit": {"state": "translated", "value": tr[k]}}
    strings[k] = {"localizations": loc}
with open(os.path.join(app, "Localizable.xcstrings"), "w", encoding="utf-8") as f:
    json.dump({"sourceLanguage": "ja", "strings": strings, "version": "1.0"}, f, ensure_ascii=False, indent=2)
# home-screen name: Japanese original, otherwise the translated title (usually "Nazotte Run")
names = {"ja": "なぞってラン"}
for lang, tr in langs.items():
    names[lang] = tr.get("なぞってラン", "Nazotte Run")
info = {"CFBundleDisplayName": {"localizations": {l: {"stringUnit": {"state": "translated", "value": v}} for l, v in sorted(names.items())}}}
with open(os.path.join(app, "InfoPlist.xcstrings"), "w", encoding="utf-8") as f:
    json.dump({"sourceLanguage": "ja", "strings": info, "version": "1.0"}, f, ensure_ascii=False, indent=2)
with open(os.path.join(here, "i18n", "languages.txt"), "w") as f:
    f.write("\n".join(["ja"] + sorted(langs)) + "\n")
print("wrote", len(T), "strings x", len(langs) + 1, "languages")
