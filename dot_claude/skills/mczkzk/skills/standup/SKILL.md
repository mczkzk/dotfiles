---
name: standup
description: ユーザーが投げたスタンドアップのラフ (チケット番号や URL の羅列、日本語混じりでもよい) を、短い英語に整えて、コピーボタンつきのページにする。「スタンドアップ」「standup」や、「What did you do yesterday?」の形の文が貼られたときに発動。何をやったか、何をやるかはユーザーが決める。投稿はしない。
argument-hint: "<ラフ>"
---

# Standup

ラフを整えるだけのスキル。ページを渡したら終わり。ユーザーは貼ったあと自分で直す。直した版を見せてもらおうとしない。直してほしいときは、ユーザーが言う。

会社やプロジェクトの名前は、このファイルに書かない。チケットの URL の形と中身は `~/work-board/board.json` にある。

## やらないこと

- ラフに無いチケットを足す、ラフにあるチケットを消す。ボードの「いま自分がやる」は候補の一覧で、今日やると決めたことではない
- 分からない状態を推測で書く。会話、ボード、チケット、PR を見ても分からなければ、その行だけ聞く
- 投稿する

ラフが無いときは、ラフをもらう。こちらから中身を提案しない。

## 書き方

質問の文はラフのものを使う。無ければ下の例の 3 つを使う。

```markdown
# スタンドアップ

---

### スタンドアップ
> 「リッチテキストをコピー」で貼る

1. What did you do yesterday?
- [ABC-123](https://example.atlassian.net/browse/ABC-123): Server OS upgrade
    - staging done
2. What will you do today?
- [ABC-123](https://example.atlassian.net/browse/ABC-123): Server OS upgrade
    - ask for review
3. Anything blocking your progress?
- None
```

- 1 行目は「何のチケットか」。チケットを知らない人にも伝わる 2〜5 語の英語。「Got release approval」のように、したことだけを書くと何の話か分からない
- 字下げした行は「今の状態」か「今日すること」。2〜5 語
- 昨日と今日に同じチケットがあれば、1 行目は同じ言葉にする
- 質問の横に補足を付けない

## 渡し方

1. `~/work-board/standup.md` に書く (毎回上書き)
2. `~/.claude/scripts/md-to-html.sh ~/work-board/standup.md` を実行する。ページが開く
3. 返事には、貼る文と、推測が混じった行があればその行だけを書く。英語の語がユーザーのレベルより上なら、短い意味を添える
