#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Adds App Store metadata to copy/ja.json and writes copy/en.json (the sources for translation).
Store text must describe only what the app really has. Add ads / in-app purchase notes when they ship."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))

ja = json.load(open(os.path.join(here, "ja.json"), encoding="utf-8"))
ja["meta"] = {
    "name": "なぞってラン",
    "subtitle": "指で道を描く、止まらないランゲーム",
    "promo": "棒人間は止まらない。あなたが描く線が、そのまま道になる。暗闇、氷、消える線、低重力…全80ステージと毎日変わるエンドレスで、世界ランキングに挑戦しよう。",
    "description": "\n".join([
        "棒人間は右へ走り続けます。あなたは指で、その足元に道を描き続けてください。",
        "描くのと走るのが同時に進む、新しい感覚のランゲームです。",
        "",
        "■ あそびかた",
        "・画面をなぞると、その線が棒人間の道になります",
        "・線を描くとインクが減ります。道に落ちているインク瓶で満タンに",
        "・トゲ、奈落、急すぎる上り坂（壁）にぶつかるとアウト",
        "",
        "■ 走り方は5種類",
        "歩き・走り・ホッピング・自転車・車。ステージごとに速さと動き方が変わります。",
        "",
        "■ 10種類のギミック",
        "消える線、暗闇、氷の線、低重力、重力強め、動くトゲ、インク少なめ、大ジャンプ、狭い通路、加速。組み合わせで毎回ちがう手ごたえ。",
        "",
        "■ 全80ステージ",
        "通常ステージ60に加えて、赤い棒人間とのレースを含むEXステージ20（アプリ内課金「EXパック」）。",
        "",
        "■ エンドレスと世界ランキング",
        "エンドレスのコースは毎日朝5時（日本時間）に変わり、その日は全員が同じコース。Game Center の「今日」と「歴代」のランキングで競えます。",
        "",
        "■ みんなで遊ぶ",
        "4けたのコードで部屋を作って、最大4人で同じステージを同時に走れます（Game Center）。相手は半透明のキャラと線で見えます。",
        "",
        "■ リプレイを共有",
        "復活なしでクリアした走りを、そのまま動画にして保存・共有できます。",
        "",
        "■ そのほか",
        "・縦画面でも横画面でも遊べます（iPhone / iPad）",
        "・キャラの色を6色から選べます",
        "・ログインなしで遊べます",
        "",
        "■ 広告と購入について",
        "本アプリは無料で遊べます。広告が表示されます。アプリ内課金「広告を消す」「EXパック」があります。",
    ]),
    "keywords": "線,描く,お絵かき,棒人間,ランゲーム,ランナー,パズル,アクション,カジュアル,ひまつぶし,指,ペン,落書き,エンドレス,ランキング",
}
json.dump(ja, open(os.path.join(here, "ja.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)

en = json.load(open(os.path.join(here, "en.json"), encoding="utf-8"))
en["title"] = "Nazotte Run"
en["meta"] = {
    "name": "Nazotte Run",
    "subtitle": "Draw the road. Never stop.",
    "promo": "The stick figure never stops: the line you draw is its road. Darkness, ice, fading lines… beat 80 stages and climb the world ranking with a new Endless course daily.",
    "description": "\n".join([
        "A stick figure keeps running to the right. You keep drawing the road under its feet with your finger.",
        "Drawing and running happen at the same time — a fresh kind of runner game.",
        "",
        "HOW TO PLAY",
        "• Trace on the screen and your line becomes the runner's road",
        "• Drawing uses ink. Grab ink bottles on the road to refill",
        "• Spikes, pits and walls that are too steep end the run",
        "",
        "5 WAYS TO RUN",
        "Walk, run, pogo stick, bike and car. Each stage changes the speed and the feel.",
        "",
        "10 GIMMICKS",
        "Fading lines, darkness, icy lines, low gravity, strong gravity, moving spikes, less ink, big jumps, narrow tunnels and speed-ups, combined in ever-new ways.",
        "",
        "80 STAGES",
        "60 main stages plus 20 EX stages, including races against a red stick figure (EX Pack, in-app purchase).",
        "",
        "ENDLESS & WORLD RANKING",
        "The Endless course changes every day at 5:00 (Japan time) and is the same for everyone that day. Compete on the Game Center “Today” and “All time” leaderboards.",
        "",
        "PLAY TOGETHER",
        "Make a room with a 4-digit code and race the same stage with up to 4 players at once (Game Center). Others appear as see-through runners with their lines.",
        "",
        "SHARE REPLAYS",
        "Turn a clear without revives into a video and save or share it.",
        "",
        "ALSO",
        "• Play in portrait or landscape (iPhone / iPad)",
        "• Pick your runner's color from 6",
        "• No sign-up needed",
        "",
        "ADS AND PURCHASES",
        "Free to play with ads. In-app purchases: Remove Ads and EX Pack.",
    ]),
    "keywords": "draw,line,stick figure,runner,doodle,pencil,finger,endless,casual,arcade,puzzle,path,ink,dash",
}
json.dump(en, open(os.path.join(here, "en.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
for k in ("subtitle", "keywords", "promo"):
    print(k, len(ja["meta"][k]), len(en["meta"][k]))
