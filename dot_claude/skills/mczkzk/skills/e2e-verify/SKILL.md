---
name: e2e-verify
description: "Playwright MCP（無ければ Chrome DevTools MCP）で PR の UI 変更を視覚的に検証する。E2Eテスト、動作確認、UI確認、スクリーンショット撮影に使う。"
argument-hint: "[env] [video] [pr | auto | verification steps]"
---

# E2E Verification

Playwright MCP を使って UI 変更を視覚的に検証する。Playwright MCP が無ければ Chrome DevTools MCP で代替する（`references/chrome-devtools-fallback.md`）。

## Setup

1. **設定ファイル読み込み** — `.claude/e2e-verify/config.yaml` を Read ツールで読む。なければユーザーに URL を聞く。テンプレートは `${CLAUDE_SKILL_DIR}/references/config-template.yaml` を参照。
2. **ブラウザ MCP** — `ToolSearch` で `mcp__playwright__browser_navigate` を取得。なければ `mcp__chrome-devtools__navigate_page` を取得し、`${CLAUDE_SKILL_DIR}/references/chrome-devtools-fallback.md` を Read して以降の `browser_*` を読み替える。どちらも無ければ中断。
3. **Component Gotchas** — 設定の `component-gotchas` パスがあれば Read ツールで読み込む。各項目の `verified:` の日付が 6 か月以上前の項目と `unverified` の項目は、頼る前に今の DOM（必要ならソース）と照合する。
4. **ターゲット環境決定** — `$ARGUMENTS` のトークンが `environments` のキー（例 `dev`）と一致すればその環境を選び、**そのトークンを `$ARGUMENTS` から除去**する（残りが検証手順の指定）。一致が無ければ top-level `url`（既定=ローカル）。決まった URL にアクセスできること。
   **`video` トークン**も同様に判定して除去する。あれば録画モードを有効にする（下記「Video (optional)」）。
5. **アプリの起動（つながらないときだけ）** — URL に `curl -sf <url>` でつながればそのまま進む。つながらないとき:
   - **localhost / 127.0.0.1 なら自分で起動する**。人に「起動してください」と頼まない。起動の仕方は次の順で決める:
     1. 設定の `start`（例 `pnpm dev`）
     2. リポジトリの起動手順スキル（`.claude/skills/*/SKILL.md` のうち、アプリの起動を説明しているもの）。あればその手順どおりに
     3. どちらも無ければ `/run` の手順（`package.json` の `scripts.dev`、Makefile、README から起動コマンドを探す）
   - バックグラウンドで起動し、`timeout 60 bash -c 'until curl -sf <url> >/dev/null; do sleep 1; done'` でつながるまで待つ（`sleep` の決め打ちはしない）。起動したことと、止めるためのポートを覚えておく
   - 起動に失敗したら（つながらない、エラーで落ちる）、出力の最後の数十行を添えて止まり、報告する。依存の入れ直しやコードの書き換えで無理に通さない
   - **dev / stg など手元以外の URL につながらないときは起動しない**。止まって報告する
6. **認証情報（ログイン必須アプリのみ）** — 使う account は、選んだ環境の `account`、無ければ top-level `account`。`.claude/config.yaml` の `accounts.<key>`（email/password）を Read で取得。`accounts` が無ければスキップ。

## Verification Steps の取得

`$ARGUMENTS`（環境トークン除去後）の内容に応じて:

- **`pr`** → PR description の Test Plan を使う (`gh pr view --json body -q .body`)
- **具体的な UI 操作手順が書かれている** → そのまま実行
- **`auto` または空** → 以下の優先順位で取得:
  1. `.claude/tasks/{ISSUE-KEY}/review.md` の Verification Steps
  2. PR description の Test Plan (`gh pr view --json body -q .body`)
  3. 見つからなければ、**自分で代表的なハッピーパスを組み立てる**（下記）
  4. 組み立てられなければユーザーに聞く

### シナリオが無いときに組み立てる

人に頼む前に、読めるものから代表的な流れを作る。

- **変更がある場合**（既定のブランチとの差分 `git diff <base>...HEAD`、または作業ツリーの差分）: 差分から、変更が画面に現れる場所（ページ、コンポーネント、それを開くルート）と操作を割り出し、そこを通る流れを組み立てる。変更した画面にたどり着くまでの操作も含める
- **変更が画面に現れない場合**（依存の更新、設定の変更など）: README、ルーティングの定義、ナビゲーションのメニューから主な画面を選び、各画面を開いて基本の操作を 1 つずつ試すスモーク寄りの流れにする。全画面を網羅しない（5〜8 手順が目安）
- どちらも、手順ごとに「何をして、何が見えれば OK か」を書く
- **実行する前に、組み立てた手順の一覧を見せて**から進める。直されたらそれに従う
- 出力の先頭に「手順は差分（または README など）から組み立てたもの」と書く。PR の Test Plan と取り違えないため

### UI ステップのフィルタリング

取得した手順から **ブラウザで実行可能な UI 操作ステップだけ** を抽出する。以下は SKIP:
- ユニットテスト実行 (テストランナーの起動)
- コードレビュー観点 (命名、型、パターン)
- 「コードを読んで確認」系
- 純粋にサーバー / DB / API 内部だけを確認するステップ (UI に現れない処理)

**SKIP の範囲は「そもそもブラウザ操作で表現できないステップ」に限る。**
UI で観測できる挙動を、前提条件(フラグ・特定データ・失敗状態など)が未整備という理由だけで
SKIP してはいけない。その場合は次節の手順で前提条件を能動的にセットアップしてから実行する。
なお DB / API は、**UI 操作の前提づくりや結果の裏取り(補助)** としては積極的に使ってよい。
対象外なのはあくまで「UI を介さない単独の確認ステップ」。

## 前提条件の能動的セットアップ(SKIP する前に検討する)

検証対象の挙動が、初期状態では踏めない経路にある場合が多い(隠れ機能、特定の初期データ、
エラー時の分岐など)。「環境がそうなっていない」を理由に安易に SKIP せず、**まず自分で
その状態を作り出せないか** を検討する。作り出せるなら実行し、作り出せない/危険な場合のみ SKIP する。

主な手段(いずれも実施後の**原状復帰が必須**):

1. **フラグ / 設定の切替** — 機能フラグや設定値で分岐する挙動は、ローカルの設定・コードを
   **一時的に上書き** して再現する(必要ならサーバー再起動)。テスト手順に「フラグを切り替えて」
   等の記述があれば、それはセットアップ指示であって SKIP 理由ではない。
2. **必要データの作成** — 対象状態のデータが存在しなければ **自分で作る**。
   優先度: できる限り **UI 操作で作成**(実利用に近い) → 難しければ DB / API で直接投入。
   投入前に元の値を記録しておく。
3. **失敗経路の検証** — エラーハンドリングや「途中失敗で不整合が残る」等の経路は、
   ネットワークリクエストのブロック / モック、レスポンス改変などで**意図的に失敗を注入**して再現する。
4. **原状復帰(必須)** — 一時的に変更したコード・設定・データは検証後に**必ず元へ戻す**。
   コード/設定はバージョン管理の差分が消えたこと、データは記録した元値へ戻ったことを**明示的に確認**する。
   復帰できない恐れがある操作は、事前にバックアップ or コピー上で行う。

**本当に SKIP してよいのは**、セットアップが技術的に不可能、または不可逆で安全な復帰手段が無い場合のみ。
その際も出力に「なぜ実施できないか」と「実施するなら必要なセットアップ」を必ず書く(単なる SKIP は不可)。


## 敵対的シナリオを自分で1つ作る(渡された手順=ハッピーパスと疑う)

`review.md` や PR の Test Plan の手順は、**書いた人が「動く」と思っているケース**=ハッピーパス。
それを忠実に再現するだけでは「動く証拠」しか得られず、**普通の入力で結果が返らなくなる不具合**は
すり抜ける(チケットの数値例は必ず成立するよう作られている)。

そこで、渡された手順に加えて **核心出力が壊れる negative シナリオを最低1つ自分で構築して実行する**:

- 対象が **ソルバー / 最適化 / バリデーション / 配分 / 計算**、または入力を**分割・制約する新ルール**
  (カテゴリ・テナント・通貨・単位・地域・ステータス等)を足す変更なら必須。
- 例のカバーしない入力を UI で作る: **分割単位ごとに需給が不均衡**、未設定/未割当メンバー混在、
  ゼロ値、レート違いの混在 など。
- 期待する観測: 「解が得られない」「空表示」「エラー」など**結果が返らない状態が
  不当に起きないか**。起きるなら NG として、それを起こした具体的入力を出力に明記する。
- 前提づくりは前節の「能動的セットアップ」(データ作成・フラグ切替)を使い、**実施後は原状復帰**。

これは前節「失敗経路の検証(失敗注入)」とは別軸。あちらは*エラー処理*の確認、こちらは
*正常入力なのに核心出力が生成されない*ことの確認。


## Navigation

### Primary: Snapshot-based

`browser_snapshot` でページ構造を読み、要素を特定して操作する。
設定に `prefer-selector` があれば、その属性を持つ要素を優先的に使う。

### Assist: Navigation recipes

設定の `navigation-recipes` パスにレシピYAMLがある場合、画面への到達手順の参考にする。
レシピはあくまで参考。実際の操作はスナップショットの `ref` を使う。

## Execution

1. **Navigate** — Setup 4 で決めたターゲット URL にアクセス。
2. **Login** — ログインフォームが出たら email/password を入力して送信、`browser_wait_for` で遷移を待つ。出なければスキップ。
3. **Follow steps** — スナップショットで要素を特定 → クリック/入力 → 次のステップ。
4. **Screenshot at key points** — 検証ポイントで撮影。**全画面の素撮りをそのまま証拠にしない。関係する領域だけに切り取る**（下記「Cropping and annotation」）。
5. **Rapid capture** — クリック直後の状態（スピナー等）を撮りたい場合は `browser_run_code` で操作とスクリーンショットを一括実行。
6. **Wait appropriately** — ページ遷移やデータロード後は `browser_wait_for` で 2-5 秒待つ。

### Screenshot output

スクリーンショットはタスクスコープ `.claude/tasks/{ISSUE-KEY}/screenshots/<step-N>-<description>.png` に保存する。
`browser_take_screenshot` の `filename` は保存先が当てにならない（相対名がリポジトリルートに落ちることがある）ので、`browser_run_code_unsafe` から `page.screenshot({path: <絶対パス>})` で撮る（下記「切り取り」と同じ）。
タスクが特定できない場合 (PR ベース等) は scratchpad の絶対パスに保存する。**リポジトリルートにファイルを散らかさない。**

撮影と同じディレクトリに **`README.md`** を必ず置く。スクショだけだと後から「何の画面か」が分からなくなるので、ファイル別の観察事項 + 検証結果サマリ + 未確認/制約 を書く。

### Cropping and annotation — 貼って伝わる証拠にする

**1600×900 の素撮りで関係箇所が 2 割しかない画像は醜い。まず切り取る。** 注釈はその後、
「切り取っただけでは結論が読めないとき」にだけ足す。順序を逆にすると枠とラベルが増殖する。

#### 1. 切り取り（必須）

`browser_take_screenshot` に clip は無いので `browser_run_code_unsafe` から
`page.screenshot({path, clip})` を使う。**clip は対象の外接矩形 + 余白 28px 程度**。
0〜8px だと枠線が画像の縁に接してギリギリに見える。

```js
async (page) => {
  const b = JSON.parse(await page.evaluate(() => { /* 対象の rect を返す */ }));
  const P = 28, vw = 1680, vh = 900;
  const clip = {x: Math.max(0, b.x1-P), y: Math.max(0, b.y1-P),
    width: Math.min(vw, b.x2+P) - Math.max(0, b.x1-P),
    height: Math.min(vh, b.y2+P) - Math.max(0, b.y1-P)};
  await page.screenshot({path: '<abs path>', clip});
}
```

モーダルやダイアログは**そのモーダルの矩形**を clip にする。左パネルの 1 項目なら
その項目 + 数十 px。対象が画面外なら `scrollIntoView({block:'center'})` してから測る。

**切り取り幅は貼った先の表示幅を決める**ので、貼る場所の列幅を先に知っておく。retina で撮ると
PNG は見えていた大きさの 2 倍になるため、**PNG 幅が「列幅 × 2」を超えたら縮小されて読めなくなる**。
GitHub の PR 本文なら列幅は約 814px なので PNG は 1600px 程度が上限。超えるなら主張に関係ない列を
落とすか 2 枚に分ける。

貼るときは **`width` を自分で指定する**。GitHub はアップロード時に `width="<PNG 幅>"` を入れるので、
retina (`scale: device`) で撮った画像はそのままだと 2 倍で表示される。**PNG の寸法の半分**を渡すと
画面で見たとおりの 1:1 になる。`scale: css` で撮った画像は等倍なので PNG 幅のままでよい。
`getBoundingClientRect().width / (naturalWidth / 2)` が 1.0 になることで確かめられる。

#### 2. 注釈は「素の画像で結論が出ないとき」だけ

判定: **レビュアーに何を結論させたいかを言葉にして、切り取った画像だけでそれが強制されるか**を問う。

| 状況 | 注釈 |
|---|---|
| 画面の中身がそのまま結論（ファイル名と件数が主張、項目が 1 つだけ変わった） | **枠なし**。切り取りだけ |
| どこを見るかが曖昧（画面内に似た要素が並ぶ） | **枠 1 つ**。ラベルなし（手順の本文が説明している） |
| N 件の対比が主張（3 件 + 1 件、リンクあり/なし） | **枠を N 件すべてに**。1 件だけ囲むと「これが壊れている」に読める。短いタグを添える |

ラベルは長文の凡例ボックスではなく **数語のタグ**（`spreading x3` など）で足りることが多い。
タグは**証拠になっている値（サイズ列・件数・日時など）に被せない**。空いている列や余白に置く。
色: 🔴 変化した主役 / 🟠 対になる別の側 / 🟢 不変の対照。

#### 3. DevTools の画面が要るとき

Network の Payload、Console、Performance など **DevTools 自体**を撮る必要があるなら
`references/devtools-capture.md` を読む。Playwright MCP のブラウザでは撮れないが、
**DevTools ウィンドウは CDP の page ターゲットなので、ポート付きで起動した Chrome になら
接続して撮れる**（追加ライブラリ不要）。「撮れないからテキストで代用」は最後の手段。

#### 4. 実装

`browser_evaluate` で **ライブ画面に overlay div を注入 → そのまま撮影**（ピクセル完全一致、
外部ライブラリ不要）。枠は `position:fixed` / `border:3px solid` / `pointerEvents:none` /
大きい `zIndex`、**対象の外周だけ**を囲んで中身を隠さない。撮影後に
`document.querySelectorAll('.__hl').forEach(e=>e.remove())` で必ず片付ける。

**UI の見た目を撮影用に改変しない**（列幅を CSS で広げて省略表示を解除する等）。
レビュアーが実際に見る画面と違うものを見せることになる。名前が省略されて主張が読めないなら、
タグや手順本文の文字で補う。

**before/after は同一フレーミング**で撮る。1 箇所だけ変わる並びにすると差分が刺さる。

再利用スニペット:

```js
() => {
  const box=(el,color)=>{const r=el.getBoundingClientRect();const d=document.createElement('div');d.className='__hl';
    Object.assign(d.style,{position:'fixed',left:(r.x+2)+'px',top:(r.y+2)+'px',width:(r.width-6)+'px',height:(r.height-6)+'px',
      border:'3px solid '+color,borderRadius:'4px',boxSizing:'border-box',zIndex:2147483647,pointerEvents:'none'});
    document.body.appendChild(d);};
  const legend=(x,y,html)=>{const l=document.createElement('div');l.className='__hl';
    Object.assign(l.style,{position:'fixed',left:x+'px',top:y+'px',width:'345px',background:'rgba(0,0,0,0.82)',
      border:'1px solid #555',borderRadius:'6px',padding:'12px 14px',zIndex:2147483647,pointerEvents:'none',
      font:'13px sans-serif',color:'#fff',lineHeight:'1.5'});l.innerHTML=html;document.body.appendChild(l);};
  // 例: box(targetEl,'#ff2d2d'); legend(15,470,'<b>...</b>');
}
```

対象要素の特定は snapshot の `ref` でも、`browser_evaluate` 内で探してもよい。Shadow DOM を貫通するには
再帰で shadowRoot をたどる関数を使う。root 自身の shadowRoot を先にたどらないと、渡した要素の中身が 0 件になる（プロジェクトの component-gotchas に定義があればそれを使う）。

凡例に値や状態を書くときは、見た目の読み取りでなく `browser_evaluate` で DOM やコンポーネントの内部プロパティから実値を取る。**PR に載せる値は撮影時に抽出した実値**を使う。

### On failure

- `ref` が stale → スナップショット再取得
- 要素が intercept → `browser_evaluate` にフォールバック
- 手順が不明確で進めない → 現在画面のスクリーンショットを撮り、ユーザーに報告

## Video (optional)

`video` 指定時のみ。画像の撮影・切り出しは通常どおり行い、動画は**画像の補足**として追加する（レビュアーは画像なら一目で結果を読めるが、動画は再生しないと読めない）。

- 対象は **NG になったステップ**（再現動画）。NG が無ければ、核心の正常系 1 本だけ撮る。全ステップを撮らない
- 撮り方は `/mczkzk:e2e-record` スキルに従う（使い捨てデータ、録画なしでの事前通し、1 回のコードで録画、mp4 変換、フレーム一覧での確認）。ここには撮り方を書かない
- 画像の検証で前提データを作ったなら、録画の前にそのデータを録画前の状態へ戻す
- 出力の該当ステップに `- **Video**: [path]` を足す

## Post-verification

**自分で起動したアプリを止める** — Setup 5 で起動した場合だけ、`lsof -ti:<port> -sTCP:LISTEN | xargs kill` で止める。初めから動いていたものは止めない。

**Component Gotchas の同期** — 結果レポートを出す前に必ず実行する。追記ではなく同期する:

1. 書く前に、操作したコンポーネント・画面の見出しを探す。あればその節を書き換え、なければ新しい見出しを足す。見出しはコンポーネント名か画面名にする（PR 名・チケット名は見出しにしない）。クリック方法やスクショの保存先など全画面に共通する話は「共通ルール」に書き、各節に重複させない
2. 今回頼って通用した項目は `verified:` を今日の日付（`date +%F`）に更新する
3. 合わなかった項目は直すか消す。古い記述を残して訂正を追記しない
4. 新しい癖（クリックの intercept、disabled の判定、Shadow DOM の問題など）を書くときは `(verified: YYYY-MM-DD 実機|ソース|DB|環境)` を付ける
5. 座標は書かない。セレクタか座標の取り方を書く

## Output

```markdown
## E2E Verification Result

### Step 1: [手順の説明]
- **Status**: OK / NG / SKIP
- **Screenshot**: [path]
- (video 指定時、対象ステップのみ) **Video**: [path]
- **Note**: [観察事項]
- (SKIP の場合のみ) **SKIP 理由 / 必要セットアップ**: [なぜ実施できなかったか + 実施するなら何が必要か]

### Summary
- Total: N steps
- OK: N / NG: N / SKIP: N
```

SKIP を出す前に「前提条件の能動的セットアップ」を試したか自問する。試さずに SKIP した項目があれば、
出力前に戻ってセットアップを試みる。SKIP は理由と必要セットアップの明記が無い限り認めない。
