#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Writes koshinstudio.com/nazotterun/privacy/ and /contact/ into the koshin-studio site repo,
using the 1+1=4 (zentei) pages as the template (same head, header and footer)."""
import os, re

SITE = os.path.expanduser("~/Desktop/koshinstudio/koshin-studio")
MAIL = "koshinstudio88@gmail.com"

def page(template, title, desc, path, body):
    s = open(os.path.join(SITE, template), encoding="utf-8").read()
    s = re.sub(r"<title>.*?</title>", f"<title>{title} — Koshin Studio</title>", s, flags=re.S)
    s = re.sub(r'<meta name="description" content="[^"]*">', f'<meta name="description" content="{desc}">', s)
    s = s.replace("https://koshinstudio.com/zentei/privacy/", f"https://koshinstudio.com{path}")
    s = s.replace("https://koshinstudio.com/zentei/contact/", f"https://koshinstudio.com{path}")
    s = re.sub(r"<main>.*?</main>", "<main><div class=\"wrap\">\n" + body + "\n</div></main>", s, flags=re.S)
    out = os.path.join(SITE, path.strip("/"), "index.html")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    open(out, "w", encoding="utf-8").write(s)
    print("wrote", out)

privacy = f"""  <h1>なぞってラン プライバシーポリシー</h1>
  <div class="rule"></div>
  <p class="note"><a href="#en" lang="en">English below</a></p>
  <p>iPhone / iPad アプリ「なぞってラン」（英語名 Nazotte Run。以下「本アプリ」。運営：Koshin Studio）での情報の扱いです。</p>

  <h2>本アプリが集めるもの</h2>
  <p>本アプリに、アカウントの登録やメールアドレスの入力はありません。ランキングに出る名前（任意）は、端末の中と Game Center の記録の中に保存されます。ランキングを開くと、表示しない名前の一覧（小さなファイル）を koshinstudio.com から読み込みます。このとき、Web サイトを見るときと同じ通信の情報（IP アドレスなど）が届きますが、遊んだ人を特定する目的には使いません。遊んだ記録（クリアしたステージ・タイム・エンドレスの距離・設定など）は、お使いの端末の中にだけ保存されます。アプリを削除すると消えます。</p>

  <h2>Game Center（ランキングとみんなで遊ぶ）</h2>
  <p>エンドレスの世界ランキングと「みんなで遊ぶ」は、Apple の Game Center を使います。Game Center にサインインしていると、あなたがアプリで決めた名前（決めていないときは Game Center のニックネーム）と記録（エンドレスの距離）が、Apple を通じてランキングに表示されます。「みんなで遊ぶ」では、同じ部屋の人に、ニックネームと、走っている位置・描いた線が届きます。扱いは <a href="https://www.apple.com/jp/legal/privacy/" rel="noopener">Apple のプライバシーポリシー</a>をご覧ください。Game Center にサインインしなくても、ランキング・みんなで遊ぶ以外のすべての機能で遊べます。</p>

  <h2>広告（Google AdMob）</h2>
  <p>本アプリは、Google LLC の広告サービス「Google AdMob」で広告を表示します。広告の表示・効果の測定・不正の防止のために、AdMob の仕組みが、次の情報を Google に送ります。</p>
  <ul>
    <li>広告識別子（IDFA。下の「トラッキングの許可」で許可したときだけ）、端末の種類・OS のバージョン・言語</li>
    <li>IP アドレスと、そこから分かるおおまかな地域</li>
    <li>広告の表示やタップなどの操作、アプリの動作の記録（クラッシュ・処理の速さ）</li>
  </ul>
  <p>Google での扱いは、<a href="https://policies.google.com/privacy?hl=ja" rel="noopener">Google のプライバシーポリシー</a>と<a href="https://policies.google.com/technologies/partner-sites?hl=ja" rel="noopener">Google がパートナーのアプリから得た情報の使い方</a>をご覧ください。表示する広告は、全年齢向けの内容に限っています。</p>

  <h2>トラッキングの許可と、同意の設定</h2>
  <p>初めて起動したあと、iPhone の「トラッキングの許可」の確認が出ます。許可しなくても、すべての機能で遊べます（その場合、広告は、あなたに合わせないものになります）。あとから iPhone の「設定」→「プライバシーとセキュリティ」→「トラッキング」で変えられます。法律で同意が必要な地域では、Google の同意の画面が出ます。本アプリの「設定」から、いつでも選び直せます。</p>

  <h2>通知</h2>
  <p>「今日のコース」のお知らせは、端末の中で予約する通知です。通知のために情報を送ることはありません。iPhone の「設定」→「通知」で止められます。</p>

  <h2>購入</h2>
  <p>アプリ内の購入（「広告を消す」「EXパック」とそのセット）の支払いは、Apple が行います。運営者は、支払いの情報や Apple ID を受け取りません。</p>

  <h2>外部に送られる情報（電気通信事業法にもとづく公表）</h2>
  <p>送信先：Google LLC（Google AdMob）／送られる情報：上の「広告」に書いたもの／目的：広告の表示・効果の測定・不正の防止。送信先：Apple Inc.（Game Center）／送られる情報：上の「Game Center」に書いたもの／目的：ランキングと、みんなで遊ぶ機能。</p>

  <h2>子どもについて</h2>
  <p>年齢は尋ねていません。年齢に関わる情報も集めていません。</p>

  <h2>このページの更新と、お問い合わせ</h2>
  <p>2026 年 11 月 29 日に作り、12 月 2 日に、ランキングの名前について書き足しました。内容を変えたときは、このページで知らせます。ご質問は <a href="/nazotterun/contact/">お問い合わせ</a> へどうぞ。</p>

  <h2 id="en" lang="en">Privacy Policy (English)</h2>
  <div lang="en">
  <p>This policy covers the iPhone / iPad app “Nazotte Run” (the “App”), operated by Koshin Studio.</p>
  <p><strong>What the App collects:</strong> The App has no account and asks for no email. The ranking name (optional) is stored on your device and inside your Game Center score. When the ranking is opened, the App reads a small list of hidden names from koshinstudio.com; as with any website, your IP address reaches the server, and we do not use it to identify you. Your progress (cleared stages, times, Endless distances, settings) is stored only on your device and is deleted when you delete the App.</p>
  <p><strong>Game Center (ranking and multiplayer):</strong> The Endless world ranking and “Together” use Apple’s Game Center. If you are signed in, the name you chose in the App (or your Game Center nickname) and your Endless distance are shown on the leaderboards through Apple. In “Together”, players in the same room receive your nickname, your runner’s position and the lines you draw. See <a href="https://www.apple.com/legal/privacy/" rel="noopener">Apple’s Privacy Policy</a>. Everything except the ranking and “Together” works without Game Center.</p>
  <p><strong>Ads (Google AdMob):</strong> The App shows ads through Google AdMob, operated by Google LLC. To serve ads, measure them and prevent fraud, the AdMob SDK sends Google: the advertising identifier (IDFA, only if you allow tracking), device model, OS version and language; IP address and approximate location derived from it; ad impressions and taps; and diagnostics (crashes, performance). See <a href="https://policies.google.com/privacy" rel="noopener">Google’s Privacy Policy</a> and <a href="https://policies.google.com/technologies/partner-sites" rel="noopener">how Google uses information from partner apps</a>. Ads are limited to content suitable for all ages.</p>
  <p><strong>Tracking and consent:</strong> iOS asks whether to allow tracking. You can play everything without allowing it (ads will not be personalized). You can change this later in Settings → Privacy &amp; Security → Tracking. Where the law requires consent, Google’s consent form is shown; you can change your choice any time in the App’s settings.</p>
  <p><strong>Notifications:</strong> The daily “Today’s course” reminder is scheduled on your device; nothing is sent for it.</p>
  <p><strong>Purchases:</strong> In-app purchases (“Remove Ads”, “EX Pack” and the bundle) are processed by Apple. We do not receive your payment details or Apple ID.</p>
  <p><strong>Children:</strong> We do not ask for age or collect age-related information.</p>
  <p><strong>Updates and contact:</strong> Created on November 29, 2026; ranking names added on December 2, 2026. Changes will be posted on this page. Questions: <a href="/nazotterun/contact/">Contact</a>.</p>
  </div>"""

contact = f"""  <h1>なぞってラン お問い合わせ</h1>
  <div class="rule"></div>
  <p class="note"><a href="#en" lang="en">English below</a></p>
  <p>不具合のご報告、ご意見、不適切な広告やランキングの名前のご報告は、メールでお送りください。名前のご報告には、24 時間以内に対応します。</p>
  <p><a href="mailto:{MAIL}?subject=%E3%81%AA%E3%81%9E%E3%81%A3%E3%81%A6%E3%83%A9%E3%83%B3">{MAIL}</a></p>
  <p>不具合のときは、iPhone / iPad の機種・iOS のバージョン・どの画面で何をしたか（ステージ番号など）を書いていただけると、早く直せます。不適切な広告は、いつ・どんな広告だったかを書いてください。</p>
  <h2>よくある質問</h2>
  <p><strong>機種変更や再インストールで、「広告を消す」「EXパック」が消えた。</strong><br>アプリの「設定」→「購入を復元」を押してください（購入したときと同じ Apple ID でサインインしている必要があります）。</p>
  <p><strong>遊んだ記録を引き継ぎたい。</strong><br>記録は端末の中にだけあり、別の端末へは引き継げません。</p>
  <p><strong>ランキングに載らない。</strong><br>iPhone の「設定」→「Game Center」でサインインしてください。</p>
  <p><a href="/nazotterun/privacy/">プライバシーポリシー</a></p>

  <h2 id="en" lang="en">Contact (English)</h2>
  <div lang="en">
  <p>For bug reports, feedback, or reports of inappropriate ads or ranking names (handled within 24 hours), please email <a href="mailto:{MAIL}?subject=Nazotte%20Run">{MAIL}</a>. For bugs, please include your device model, iOS version and what you did on which screen (stage number, etc.).</p>
  <p><strong>“Remove Ads” or “EX Pack” disappeared after reinstalling or changing devices.</strong> Open Settings in the App and tap “Restore Purchases” (sign in with the same Apple ID you used to buy).</p>
  <p><strong>Moving progress to another device:</strong> Progress is stored only on your device and cannot be transferred.</p>
  <p><strong>My score is not on the ranking:</strong> Sign in to Game Center in the iPhone Settings app.</p>
  <p><a href="/nazotterun/privacy/">Privacy Policy</a></p>
  </div>"""

page("zentei/privacy/index.html", "なぞってラン プライバシーポリシー",
     "iPhone / iPad アプリ「なぞってラン」での情報の扱い。アプリは情報を集めず、広告（Google AdMob）とランキング（Game Center）だけが外部に情報を送ります。",
     "/nazotterun/privacy/", privacy)
page("zentei/contact/index.html", "なぞってラン お問い合わせ",
     "iPhone / iPad アプリ「なぞってラン」の不具合・ご意見・不適切な広告のご報告先。",
     "/nazotterun/contact/", contact)

terms = f"""  <h1>なぞってラン ランキングの名前のきまり</h1>
  <div class="rule"></div>
  <p class="note"><a href="#en" lang="en">English below</a></p>
  <p>iPhone / iPad アプリ「なぞってラン」のランキングに、自分で決めた名前を出すときのきまりです。名前を保存すると、このきまりに同意したことになります。</p>
  <h2>使ってはいけない名前</h2>
  <ul>
    <li>ほかの人を傷つける・差別する・脅す・性的な・暴力的な言葉</li>
    <li>本名、電話番号、SNS の ID など、自分やほかの人の個人情報</li>
    <li>ほかの人や会社、運営者になりすます名前</li>
    <li>宣伝や、法律に反するもの</li>
  </ul>
  <h2>守られないとき</h2>
  <p>不適切な名前は許しません。見つけたとき、または報告を受けたときは、24 時間以内に確認し、ランキングに表示しないようにします。繰り返す人の記録は、表示しません。</p>
  <h2>通報と非表示</h2>
  <p>ランキングの行をタップすると、その人を通報したり、自分の端末に表示しないようにできます。メールでも受け付けています：<a href="mailto:{MAIL}?subject=Nazotte%20Run">{MAIL}</a></p>
  <p><a href="/nazotterun/privacy/">プライバシーポリシー</a>　<a href="/nazotterun/contact/">お問い合わせ</a></p>

  <h2 id="en" lang="en">Rules for ranking names (English)</h2>
  <div lang="en">
  <p>These rules apply when you show a name of your choice in the ranking of “Nazotte Run”. By saving a name, you agree to them.</p>
  <p><strong>Not allowed:</strong> offensive, discriminatory, threatening, sexual or violent words; personal information (real names, phone numbers, social media IDs) of yourself or others; impersonating other people, companies or the operator; advertising or anything illegal.</p>
  <p><strong>No tolerance:</strong> there is no tolerance for objectionable names or abusive players. Reports are reviewed within 24 hours and such names are removed from the ranking; repeat offenders’ entries are hidden.</p>
  <p><strong>Report and hide:</strong> tap a row in the ranking to report the player or hide them on your device, or email <a href="mailto:{MAIL}?subject=Nazotte%20Run">{MAIL}</a>.</p>
  <p><a href="/nazotterun/privacy/">Privacy Policy</a> · <a href="/nazotterun/contact/">Contact</a></p>
  </div>"""
page("zentei/contact/index.html", "なぞってラン ランキングの名前のきまり",
     "iPhone / iPad アプリ「なぞってラン」のランキングに出す名前のきまりと、通報の方法。",
     "/nazotterun/terms/", terms)
# the operator's list of hidden players / names (SHA-256); never overwritten once it exists
bl = os.path.join(SITE, "nazotterun", "blocklist.json")
if not os.path.exists(bl):
    open(bl, "w", encoding="utf-8").write('{"players":[],"names":[]}\n')
