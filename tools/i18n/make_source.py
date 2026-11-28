#!/usr/bin/env python3
"""Writes tools/i18n/source.json: every on-screen string (Japanese key, English, a note for translators).
Run after adding strings to tools/make_strings.py."""
import json, os

here = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(here, "..", "make_strings.py"), encoding="utf-8").read()
T = eval(s[s.index("T = {") + 4:s.index("\n}\n") + 2])

N = {
    "+インク": "popup when the runner picks up an ink bottle (short)",
    "50kg": "label painted on a weight on the runner's head (keep as is)",
    "EX%lld": "extra stage name, e.g. EX3 (keep 'EX')",
    "EXパック": "shop button: buy the EX stage pack",
    "EXステージ": "title button / screen title for the extra stages",
    "EX全部クリア！": "all extra stages cleared",
    "RACE": "tiny tag on a stage tile (uppercase, very short; may stay RACE)",
    "%@ 秒": "clear time; %@ is like 12.3; seconds unit",
    "%lldm": "distance to the rival on a small tag, no space",
    "%lld m": "distance in metres",
    "車": "runner type: car", "オフ": "setting: off", "オン": "setting: on",
    "加速": "stage gimmick: the runner speeds up",
    "振動": "setting: vibration / haptics", "暗闇": "stage gimmick: darkness",
    "歩き": "runner type: walking", "設定": "settings", "走り": "runner type: running",
    "あと %lld m": "result after a death: metres left to the goal",
    "もどる": "back button (short)", "やめる": "quit the run (accessibility label)",
    "インク": "label of the ink meter (short)", "低重力": "stage gimmick: low gravity",
    "氷の線": "stage gimmick: drawn lines are icy", "準備中": "tiny note under a disabled button: coming soon",
    "自転車": "runner type: bicycle",
    "ベスト %lld m　/　%@で終了": "endless result: best distance, and the stage type (%@) where the run ended",
    "クリア %lld / %lld　/　エンドレス最高 %lld m": "title screen footer: stages cleared / total, endless best distance",
    "ゴンッ!": "big comic sound effect when hitting a wall (like BONK!)",
    "みんなで": "title button: play together with friends (multiplayer)",
    "もう一回": "button: retry", "クリア！": "stage cleared!", "ショップ": "settings section: shop",
    "スタート": "button: start", "動くトゲ": "stage gimmick: moving spikes",
    "描けない": "text drawn over a zone where you cannot draw (short)", "時間切れ": "time up",
    "消える線": "stage gimmick: drawn lines fade away", "狭い通路": "stage gimmick: narrow tunnel",
    "落ちた…": "death: fell", "重力強め": "stage gimmick: strong gravity",
    "ステージ%lld": "stage name, e.g. Stage 13", "エンドレス": "endless mode",
    "キャラの色": "setting: runner colour", "タイトルへ": "button: back to the title screen",
    "ホッピング": "runner type: pogo stick", "壁に激突…": "death: crashed into a wall",
    "大ジャンプ": "stage gimmick: big jumps", "広告を消す": "shop button: remove ads",
    "復活する（1回だけ）": "button: revive (only once per run)", "インク少なめ": "stage gimmick: less ink",
    "ステージ選択": "screen title: stage select",
    "今日のコース %lld/%lld（朝5時に変わる）　今日のベスト %lld m　/　歴代 %lld m":
        "endless lobby info. Use positional args: %1$lld = month, %2$lld = day, %3$lld = today's best, %4$lld = all-time best. "
        "Write the date the natural way for the language. The course changes every day at 5:00 Japan time.",
    "ステージ選択へ": "big title button: go to stage select / play",
    "なぞってラン": "game title (brand). Use 'Nazotte Run' (do not translate) unless the script is non-Latin and a short transliteration reads better",
    "奈落に落ちた…": "death: fell into the abyss", "次のステージへ": "button: next stage",
    "トゲに刺さった…": "death: hit a spike", "自己ベスト更新！": "new personal best!",
    "トゲの谷に落ちた…": "death: fell into a spike pit", "全ステージクリア！": "all stages cleared!",
    "天井のトゲに刺さった…": "death: hit the spiked ceiling",
    "赤い棒人間に先を越された…": "lost the race: the red stick figure reached the goal first",
    "なぞるとスタート。指は離してもOK": "hint before a run: draw (trace) to start; you may lift your finger",
    "（復活あり：タイムは記録されない）": "appended right after the stage name: (revived: time not recorded). Begin with a space if the language uses spaces",
    "音を消す": "accessibility: mute", "音を出す": "accessibility: turn sound on",
    "1〜30": "page label: stages 1 to 30", "31〜60": "page label: stages 31 to 60",
    "横にスクロールすると31〜60": "hint: swipe sideways for stages 31-60",
    "クリアすると次のステージが開く。黄色はクリア済み": "hint on stage select: clearing a stage unlocks the next; yellow tiles are cleared",
    "世界ランキング": "section title: world ranking", "今日": "ranking tab: today", "歴代": "ranking tab: all time",
    "読み込み中…": "loading…",
    "ランキングは Game Center にサインインすると見られる": "message: sign in to Game Center to see the ranking (keep 'Game Center')",
    "ランキングを読み込めなかった": "error: could not load the ranking",
    "今日はまだ誰も登録してない": "no scores today yet", "まだ誰も登録してない": "no scores yet",
    "あなたは %lld位 / %lld人": "your rank: #%lld out of %lld players (use %1$lld / %2$lld if you reorder)",
    "%lld. %@": "ranking row: rank number and player name (keep as is)",
    "今日のコース": "notification title: today's course",
    "エンドレスのコースが新しくなった。今日の1位をねらおう": "notification body: a new endless course is out, go for today's #1",
    "フォント：Zen Maru Gothic（SIL Open Font License 1.1）": "font credit; keep the font and licence names in Latin letters",
    "くろ": "colour name: black", "あお": "colour: blue", "みどり": "colour: green",
    "むらさき": "colour: purple", "オレンジ": "colour: orange", "ピンク": "colour: pink",
}

missing = [k for k in T if k not in N]
if missing:
    raise SystemExit("add notes for: " + repr(missing))
out = [{"key": k, "en": T[k], "note": N[k]} for k in sorted(T)]
with open(os.path.join(here, "source.json"), "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, indent=1)
print("source.json:", len(out), "strings")
