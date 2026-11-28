# なぞってラン 画像生成のお願い（ChatGPT / Fable 5.2 用）

ストアのスクリーンショットとアイコンに使うイラストを、画像生成 AI で作ってください。できた画像は `store/art/` に、下の「ファイル名」で置いてください。置いたら Claude が、実際のプレイ画面と見出しに組み合わせて、全言語・全サイズで書き出します。

## 必ず守ってほしい絵柄（全部の画像に共通）
ゲームの見た目とかけ離れると、審査や口コミで「実際と違う」と言われます。次の点を守ってください。
- **参考画像を添えて生成する**:`store/ref/` の画像（ゲームの実際の画面）を必ず一緒に渡す。
- **キャラ**:頭が白い丸、体は太い黒のマーカー線の棒人間。顔は描かない。首に赤いマフラーを巻く（走りのときだけ）。
- **背景**:白い方眼ノート（薄い青の方眼）。
- **色**:黒（#24242c）、赤（#e3342f、トゲ）、黄色（#ffd400、蛍光ペン）、黄緑（#8fd62a、インク）だけ。
- **トゲ**:赤い星形のギザギザ（黒いフチ付き）。**インク瓶**:黄緑のビン。
- **文字を入れない**:見出しは Claude が全言語で入れる。

## 1. キービジュアル（いちばん大事）
- ファイル名:`store/art/hero.png`
- サイズ:縦長 1290×2796 か、それより大きい同じ比率
- プロンプト（英語のほうが安定します）:

```
Vertical mobile game key art, 1290x2796. A hand-drawn stick figure with a white round head, thick black marker
lines and a red scarf, sprinting to the right at full speed on a road being drawn by a giant pencil right in
front of its feet. Dynamic diagonal composition from bottom-left to top-right, strong perspective, manga speed
lines, motion blur on the legs. Background: white graph-paper notebook page with light blue grid, slightly
curled. Around: red spiky star-shaped hazards with black outline, a bright yellow-green ink bottle flying,
splashes of yellow and pink highlighter ink, small confetti. Bold, clean, high contrast, playful doodle style,
like a premium casual game ad. Leave the top 25% and the bottom 15% fairly empty (plain notebook paper) for text.
No text, no logo, no watermark. Match the style of the attached screenshots exactly (stick figure proportions,
colors #24242c, #e3342f, #ffd400, #8fd62a).
```

## 2. 走り方5種の決めポーズ（透明背景）
- ファイル名:`store/art/pose_run.png`、`pose_pogo.png`、`pose_bike.png`、`pose_car.png`、`pose_walk.png`
- サイズ:正方形 1500×1500 以上、**背景透明**（透明にできなければ真っ白で。Claude が抜きます）
- プロンプト（`{{走り方}}` の所を入れ替えて5回）:

```
Single character illustration on a transparent background. A hand-drawn stick figure (white round head,
no face, thick black marker lines) {{走り方}}, in a dynamic, exaggerated action pose seen from the side,
facing right, with short black speed lines behind it. Doodle style drawn with a thick marker, clean edges,
colors only #24242c black, #e3342f red, #ffd400 yellow, #8fd62a yellow-green. No text, no background, no shadow
on the floor. Match the attached screenshot's style exactly.
```

`{{走り方}}` に入れる文:
- run:`sprinting with a red scarf flying behind`
- pogo:`bouncing high on a pogo stick with a red coil spring`
- bike:`pedaling a simple line-drawn bicycle very fast, leaning forward`
- car:`driving a small cartoon red car seen from the side, with speed lines`
- walk:`walking confidently, holding a flashlight that casts a yellow beam`

## 3. アプリアイコン（今のアイコンを超えるもの）
- ファイル名:`store/art/icon.png`
- サイズ:1024×1024、角は丸めない（iPhone が自動で丸める）。**透明部分なし**
- 今のアイコン（`store/ref/app_icon_current.png`）を添えて：

```
iOS app icon, 1024x1024, square, no rounded corners, no transparency. A hand-drawn stick figure with a white
round head and red scarf running fast to the right on a thick black pencil line that a yellow pencil is drawing
right in front of it. White graph-paper background, one red spiky star hazard, a yellow-green highlighter glow
under the fresh part of the line. Bold, simple, readable at small size, thick outlines, high contrast. Colors only
#24242c, #e3342f, #ffd400, #8fd62a and white. No text.
```

## うまくいかないとき
- 棒人間に顔や手足の厚みが付いてしまう:`stick figure made of single thick lines, no body volume, no face` を足す。
- 色が増える:`limited palette: black, red, yellow, yellow-green, white only` を足す。
- 何枚か作って、いちばん良いものを置いてください。迷ったら全部 `store/art/候補/` に入れてもらえれば、Claude が選びます。
