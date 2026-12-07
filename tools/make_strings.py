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
    "%@　ホストのスタートを待ってる": "%@  Waiting for the host to start",
    "%@（自分）": "%@ (you)",
    "4けたのコードで、最大4人で同じステージを走れます。": "Share a 4-digit code and race the same stage with up to 4 players.",
    "EXパックを買う": "Buy EX Pack",
    "いる人（%lld人まで）": "Players (up to %lld)",
    "つながらなかった。もう一度ためしてください": "Couldn't connect. Please try again.",
    "なぞってランは、広告で無料で遊べるようにしています。次の画面で許可すると、あなたに合った広告が表示されやすくなります。許可しなくても、すべての機能で遊べます。": "Nazotte Run is free thanks to ads. If you allow it on the next screen, ads are more likely to match your interests. You can play everything either way.",
    "または": "or",
    "みんなで遊ぶ": "Play Together",
    "みんなで遊ぶには Game Center にサインインしてください": "Sign in to Game Center to play together.",
    "ステージ": "Stage",
    "ステージを変える": "Change stage",
    "ストアにつながらなかった": "Couldn't reach the App Store.",
    "ホスト": "Host",
    "ホストがいない": "No host in this room",
    "ホストの操作を待ってる": "Waiting for the host…",
    "リプレイを動画で共有": "Share replay video",
    "動画を作成中… %lld%%": "Making video… %lld%%",
    "参加する": "Join",
    "同じコードの人を待っています…": "Waiting for players with the same code…",
    "広告についてのお願い": "About ads",
    "広告の同意の設定": "Ad consent settings",
    "復活まで %lld": "Back in %lld",
    "結果": "Results",
    "続ける": "Continue",
    "購入できなかった": "Purchase failed.",
    "購入を復元": "Restore Purchases",
    "購入を確認できなかった": "Couldn't verify the purchase.",
    "購入済み": "Purchased",
    "赤い棒人間とのレースを含む、20のEXステージ。本編をクリアしていなくても遊べます。": "20 EX stages, including races against the red runner. Playable without clearing the main stages.",
    "走行中 %lld m": "Running %lld m",
    "部屋": "Room",
    "部屋を作る": "Create a room",
    "部屋コード": "Room code",
    "広告を見て復活（1回だけ）": "Watch an ad to revive (once)",
    "広告を見て次のステージへ": "Watch an ad – Next stage",
    "EX1をおためし（1回）": "Try EX1 (once)",
    "広告を見てEX1をおためし（1回）": "Watch an ad – Try EX1 (once)",
    "許可すると、あなたに合った広告が表示されやすくなります。許可しなくても、すべての機能で遊べます。": "If you allow this, ads are more likely to match your interests. You can play everything either way.",
    "リプレイの動画を写真に保存します。": "Saves your replay videos to Photos.",
    "この端末では、みんなで遊ぶが制限されています": "Multiplayer is restricted on this device.",
    "ホストが部屋を抜けました": "The host left the room.",
    "ランキングの名前": "Ranking name",
    "ランキングに出る名前を決められます。名前は世界中の人に表示されます。": "Choose the name shown in the ranking. Everyone in the world can see it.",
    "名前": "Name",
    "英数字は10文字、かなは8文字、漢字などは4文字まで": "Up to 10 letters A–Z or digits, 8 Japanese kana, or 4 characters of other scripts",
    "この名前は使えません": "This name can't be used.",
    "ほかの人を傷つける名前、個人情報、なりすましは禁止です。違反した名前は表示されなくなります。": "No offensive names, personal information or impersonation. Names that break the rules will be hidden.",
    "利用のきまり": "Rules",
    "きまりに同意して保存": "Agree to the rules and save",
    "次に記録を更新したときから、みんなに表示されます": "Others will see it from your next new best.",
    "名前を消す": "Remove name",
    "名前を決めていない人は、Game Center のニックネームが出ます。": "Players without a name are shown with their Game Center nickname.",
    "通報して表示しない": "Report and hide",
    "この人を表示しない": "Hide this player",
    "表示しない人をもどす": "Show hidden players again",
    "くろ": "Black", "あお": "Blue", "みどり": "Green", "むらさき": "Purple", "オレンジ": "Orange", "ピンク": "Pink",
    "100人バトル": "100-Player Battle",
    "そろった！": "Everyone's here!",
    "集まっています…": "Gathering players…",
    "ほかの人 %lld人・CPU %lld人": "Players %lld · CPU %lld",
    "自分": "You",
    "%lld位": "#%lld",
    "優勝！": "Winner!",
    "トップ3！": "Top 3!",
    "トップ10！": "Top 10!",
    "抜いた人": "Beat",
    "%lld人": "%lld",
    "最高 %lld位　/　優勝 %lld回": "Best #%lld  /  Wins %lld",
    "%lld位 / %lld人": "#%lld of %lld",
    "100人で同じコースをゴールまで競走。落ちても少し待てば続きから走れる。": "Race 100 runners to the goal. Fall and you're back after a short wait.",
    "タイム": "Time",
    "落ちた回数": "Falls",
    "%lld回": "%lld",
    "ゴール！": "Goal!",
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
for plist_key, ja in (("NSUserTrackingUsageDescription", "許可すると、あなたに合った広告が表示されやすくなります。許可しなくても、すべての機能で遊べます。"), ("NSPhotoLibraryAddUsageDescription", "リプレイの動画を写真に保存します。")):
    loc = {"ja": {"stringUnit": {"state": "translated", "value": ja}}}
    for lang, tr in langs.items():
        if ja in tr:
            loc[lang] = {"stringUnit": {"state": "translated", "value": tr[ja]}}
    info[plist_key] = {"localizations": loc}
with open(os.path.join(app, "InfoPlist.xcstrings"), "w", encoding="utf-8") as f:
    json.dump({"sourceLanguage": "ja", "strings": info, "version": "1.0"}, f, ensure_ascii=False, indent=2)
with open(os.path.join(here, "i18n", "languages.txt"), "w") as f:
    f.write("\n".join(["ja"] + sorted(langs)) + "\n")
print("wrote", len(T), "strings x", len(langs) + 1, "languages")
