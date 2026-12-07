# Koshin にお願いする作業（なぞってラン）

上から順に進めると、TestFlight で遊べるようになります。

**2026-11-28 時点：1 と 2 は Claude が代行して完了**（App ID・アプリ「なぞってラン」(Apple ID 6840343445)・リーダーボード2つ（今日は 2026-11-29 5:00 JST 開始、1日ごと）。残りは 3（鍵の登録）と、PR #2 のマージ。

## 1. App Store Connect でアプリを作る（約5分）
1. https://appstoreconnect.apple.com/apps を開き、左上の「＋」→「新規 App」を押す。
2. 入力する内容：
   - プラットフォーム：iOS
   - 名前：なぞってラン（英語は Nazotte Run）
   - プライマリ言語：日本語
   - バンドルID：`com.koshin.nazotterun`（一覧に無ければ、developer.apple.com の Identifiers で「＋」→ App IDs → 説明「NazotteRun」、Bundle ID「com.koshin.nazotterun」、Capabilities で **Game Center** に印を付けて登録）
   - SKU：`nazotterun`
3. 作ったアプリのページで「サービス」タブ → 「Game Center」を開き、Game Center を有効にする。

## 2. ランキング（Game Center のリーダーボード）を2つ作る
アプリのページ → 「サービス」→「Game Center」→「リーダーボード」の「＋」から作ります。

| | 今日 | 歴代 |
|---|---|---|
| 種類 | 繰り返しリーダーボード（Recurring） | クラシック |
| 参照名 | Endless Today | Endless All Time |
| リーダーボード ID | `nazotterun.endless.daily` | `nazotterun.endless.alltime` |
| スコアの形式 | 整数 | 整数 |
| 並び順 | 高い順 | 高い順 |
| スコアの範囲 | 0〜20000 | 0〜20000 |
| 開始日時 | 次の **20:00 UTC**（日本時間 朝5時） | ― |
| 期間 / 繰り返し | 1日 / 1日 | ― |
| 表示名（日本語） | エンドレス 今日 | エンドレス 歴代 |
| 表示名（英語） | Endless Today | Endless All Time |
| 単位 | m | m |

スコアの範囲を 0〜20000 にしておくと、あり得ない距離（不正な記録）は Game Center 側で弾かれます。

## 3. GitHub に App Store Connect の鍵を登録する
弾幕メーカーで使っている鍵と同じものを使えます。
1. https://github.com/murakamikoshin/line-dash/settings/secrets/actions を開く。
2. 「New repository secret」で、次の3つを弾幕メーカーのリポジトリと同じ値で登録する。
   - `ASC_KEY_ID`
   - `ASC_ISSUER_ID`
   - `ASC_KEY_P8_BASE64`（.p8 ファイルを base64 にした文字列）
   - 値は Claude が読んではいけない秘密情報なので、Koshin が手で貼り付けてください。

## 4. PR #2 をマージする
https://github.com/murakamikoshin/line-dash/pull/2 の「Merge pull request」を押す。手動実行のワークフローは main に入っていないと動かせないため（Claude による main へのマージは安全確認で止められた）。そのあと Claude が「Core tests」と「TestFlight」を1本ずつ動かす。

## 名前について
- 2026-11-28 に「なぞってラン」に決定(旧仮題「ラインダッシュ」は LINE やチョークダッシュDX と紛らわしいため)。以下は検討時のメモ。
  - 「LINE」（メッセージアプリ）のゲームと間違えられやすい。
  - 「チョークダッシュDX」（黒板に線を描いて棒人間をゴールへ導くゲーム）と名前も中身も近い。
- 出す前に名前を決めたい。候補（まだ被りは確認していない）：「えんぴつダッシュ」「ノートランナー」「なぞってラン」「らくがきランナー」。

## 100人バトル（1.0.3）：ほかの人の走りを置く場所を作る（約10分）

100人バトルは「ほかの人の走り（録画）」と「CPU」で100人をそろえる。ほかの人の走りは iCloud（CloudKit）の公開データベースに置く。
今の 1.0.3 はこの部分を切って出している（全員 CPU）。1〜3 をやったら、`project.yml` の iCloud の2行と `Battle.swift` の `BattleCloud.enabled` を戻してビルドする。
3 をやらなくてもバトル自体は遊べる（全員 CPU になるだけ）。

1. https://developer.apple.com/account/resources/identifiers/list/cloudContainer を開き「＋」→ iCloud Containers →
   説明「NazotteRun」、Identifier `iCloud.com.koshin.nazotterun` で登録。
2. Identifiers の `com.koshin.nazotterun` を開き、Capabilities の **iCloud** に印 → 「Include CloudKit support」→
   「Configure」で 1 のコンテナを選んで保存。
3. https://icloud.developer.apple.com/dashboard → コンテナ `iCloud.com.koshin.nazotterun` → **Development** の Schema →
   Record Types の「＋」で `BattleRun` を作り、フィールドを足す：
   | 名前 | 型 |
   |---|---|
   | seed | Int(64) |
   | name | String |
   | pts | Bytes |
   | end | Int(64) |
   | fin | Int(64) |
   | dist | Int(64) |
   Indexes で `seed` に **QUERYABLE** を付ける（`recordName` にも QUERYABLE を付けておく）。
   最後に「Deploy Schema Changes…」で **Production に反映**する（TestFlight と App Store は Production を見る）。
