# 種類ごとの違い

手順 1 で見つかった種類の節だけ読む。どの節も、コマンドは対話なしで流せるものだけを書く。ここに無い種類は、同じ項目 (実行環境の選び方、版を決めている場所、一覧、範囲の中、1 つを最新に、公開日、監査、チェック) を公式の資料で調べてから進め、分かったことをこのファイルに足すようユーザーに提案する。

コマンドの書き方が古くなっていることがある。動かないときは `--help` と公式の資料で確かめる。

## JS / TS (Node、npm、pnpm、yarn、bun)

- **見分け方**: `package.json`。道具はロックファイルで分かる (`package-lock.json` / `pnpm-lock.yaml` / `yarn.lock` / `bun.lock` または `bun.lockb`)。`package.json` の `packageManager` があれば、その道具と版を使う
- **実行環境**: Node。候補は**最新の LTS** (長期サポート版) と、**今と同じメジャー版の最新版** (まだ保守中なら)。両方を SKILL.md の手順 2 の項目で比べる。版と公開日は `https://nodejs.org/dist/index.json` (`lts` の欄に系列の名前が入っていれば LTS)。系列ごとのサポートの段階と終わる日は `https://raw.githubusercontent.com/nodejs/Release/main/schedule.json` (`lts` が Active の始まり、`maintenance` が Maintenance の始まり、`end` がサポートの終わり)。セキュリティの告知は `https://nodejs.org/en/feed/vulnerability.xml` (公式の脆弱性フィード) で見る。**index.json の `security` の印だけで判断しない**: 2026-12 の 26.15.1 は重大な脆弱性の修正なのに印が無く、告知はリリースの後に出た。同じメジャー版にもっと新しいパッチ版があれば、まず告知を確かめる
- **版を決めている場所**: `.node-version`、`.nvmrc`、`.tool-versions`、`package.json` の `engines` と `volta`、CI の `node-version`、`Dockerfile` の `FROM node:`。`@types/node` を使っていればメジャー番号を Node に合わせる
- **corepack**: Node 25 からは Node に同梱されない。リポジトリが `corepack pnpm@10` のように corepack で道具を呼んでいるなら、新しい Node に `npm install -g corepack` で入れるか、呼び方を変えるかを聞く。呼び方を変えたら README なども直す
- **範囲**: `^1.2.3` は先頭の数字が同じなら上げてよい、`~1.2.3` は 2 つ目まで同じなら

| やること | npm | pnpm | yarn (2 以降) | bun |
|---|---|---|---|---|
| 一覧 | `npm outdated` | `pnpm outdated` | 一覧のコマンドが無いので、依存ごとに `npm view <名前> version` | `bun outdated` |
| 範囲の中 | `npm update` | `pnpm update` | 依存ごとに `yarn up <名前>@<範囲の中の最新版>` | `bun update` |
| 1 つを最新に | `npm install <名前>@<版>` | `pnpm update <名前> --latest` | `yarn up <名前>@<版>` | `bun add <名前>@<版>` |
| 監査 | `npm audit` | `pnpm audit` | `yarn npm audit` | `bun audit` |

- **公開日**: `npm view <名前> time --json` (どの道具でも使える)
- **周りの対応**: `npm view <他の依存> peerDependencies`、新しい版の `engines`
- **待ち時間の設定**: pnpm 10.16 以降の `minimumReleaseAge` (単位は分。7 日は `10080`)。`pnpm-workspace.yaml` に書く (無ければ作る)。待たずに入れるものは `minimumReleaseAgeExclude` に `名前@版` で並べる (名前だけでも、`@scope/*` でも通るが、範囲が広がるので使わない)。本体だけ足すと、同じときに出た部品で `ERR_PNPM_NO_MATURE_MATCHING_VERSION` が出る (biome 2.6.11 なら `@biomejs/cli-<OS>`)。エラーに出た名前を確かめて足し、通るまで繰り返す。設定を入れる前に一度だけ試すなら、コマンドに `--config.minimum-release-age=10080` を付ける。設定は版を新しく選ぶとき (`add`、`update`、ロックファイルに無い依存の `install`) だけ効き、範囲の中に 7 日たった版が無ければエラーで止まる
  ```yaml
  minimumReleaseAge: 10080
  ```
  npm、yarn、bun にも同じ働きの設定があるかもしれない。使う前に公式の資料で、名前、単位、使える版を確かめてから入れる

## Python (uv、poetry、pip)

- **見分け方**: `pyproject.toml` と `uv.lock` (uv) / `poetry.lock` (poetry) / `requirements*.txt` (pip)
- **実行環境**: Python。LTS は無い。上げ先は、主な依存が対応している中で一番新しい安定版のマイナー版 (3.x)。出たばかりのマイナー版は、依存のビルド済みの配布物 (wheel) がそろうまで待つ。今と同じマイナー版の最新のパッチ版も候補に入れて比べる (SKILL.md の手順 2)。サポート期間は `https://endoflife.date/api/python.json`
- **版を決めている場所**: `.python-version`、`pyproject.toml` の `requires-python`、CI の `python-version`、`Dockerfile` の `FROM python:`
- **範囲**: `~=1.2` は 1.x の 1.2 以上、`>=1.2,<2` など。poetry の `^1.2` は npm と同じ意味

| やること | uv | poetry | pip |
|---|---|---|---|
| 一覧 | `uv tree --outdated` | `poetry show --outdated` | `pip list --outdated` |
| 範囲の中 | `uv lock --upgrade` | `poetry update` | 固定ファイルを作る道具 (pip-tools の `pip-compile --upgrade` など) を使っていればそれで |
| 1 つを最新に | `pyproject.toml` の範囲を直して `uv lock --upgrade-package <名前>` | `poetry add <名前>@<版>` | 定義ファイルを直して入れ直す |
| 監査 | `pip-audit` が入っていれば (無ければ入れるか聞く) | 同左 | 同左 |

- **公開日**: `https://pypi.org/pypi/<名前>/json` の `releases.<版>[].upload_time`
- **周りの対応**: 新しい版の `requires-python` と、他の依存の要求 (`uv tree`、`poetry show --tree`)

## Go

- **見分け方**: `go.mod`、`go.sum`
- **実行環境**: Go。上げ先は最新の安定版 (Go は最新の 2 つのメジャー版だけを保守する)。`https://go.dev/dl/?mode=json` の先頭
- **版を決めている場所**: `go.mod` の `go` 行と `toolchain` 行、CI の `go-version`、`Dockerfile` の `FROM golang:`
- **範囲**: `go.mod` は最低の版を書く。メジャー版 2 以上は別のモジュール (`/v2` が付いた別の import の書き方) になるので、メジャー更新は import の書き換えを伴う

| やること | コマンド |
|---|---|
| 一覧 | `go list -m -u all` |
| 範囲の中 (同じメジャー版の中) | `go get -u ./...` のあと `go mod tidy` |
| 1 つを最新に | `go get <モジュール>@<版>` (メジャー更新は `/v2` などの新しいモジュールを `go get` して import を書き換える) |
| 監査 | `govulncheck ./...` が入っていれば (無ければ入れるか聞く) |

- **公開日**: `https://proxy.golang.org/<モジュール>/@v/<版>.info` の `Time`

## Rust (cargo)

- **見分け方**: `Cargo.toml`、`Cargo.lock`
- **実行環境**: Rust。上げ先は最新の stable。`rustup check` で分かる
- **版を決めている場所**: `rust-toolchain.toml` (または `rust-toolchain`)、`Cargo.toml` の `rust-version`、CI の設定
- **範囲**: `Cargo.toml` の `"1.2.3"` は npm の `^1.2.3` と同じ意味

| やること | コマンド |
|---|---|
| 一覧 | `cargo update --dry-run` (範囲の中で上がるもの)。範囲を超える最新は `cargo search <名前> --limit 1` か crates.io の API |
| 範囲の中 | `cargo update` |
| 1 つを最新に | `Cargo.toml` の版を直して `cargo update -p <名前>` |
| 監査 | `cargo audit` が入っていれば (無ければ入れるか聞く) |

- **公開日**: `https://crates.io/api/v1/crates/<名前>` の `versions[].created_at` (crates.io は User-Agent が無いと断るので、汎用の名前を付ける。個人の情報は入れない)

## Ruby (bundler)

- **見分け方**: `Gemfile`、`Gemfile.lock`
- **実行環境**: Ruby。候補は保守中の中で一番新しい安定版と、今と同じマイナー版の最新のパッチ版 (SKILL.md の手順 2 で比べる)。`https://endoflife.date/api/ruby.json`
- **版を決めている場所**: `.ruby-version`、`Gemfile` の `ruby` 行、`.tool-versions`、CI の `ruby-version`、`Dockerfile` の `FROM ruby:`
- **範囲**: `~> 1.2` は 1.x の 1.2 以上、`~> 1.2.3` は 1.2.x の 1.2.3 以上

| やること | コマンド |
|---|---|
| 一覧 | `bundle outdated` |
| 範囲の中 | `bundle update` (`Gemfile` の範囲の中で全部)。1 つだけなら `bundle update --conservative <名前>` (その gem が頼る他の gem は上げない) |
| 1 つを最新に | `Gemfile` の範囲を直して `bundle update <名前>` |
| 監査 | `bundle audit` (bundler-audit) が入っていれば (無ければ入れるか聞く) |

- **公開日**: `https://rubygems.org/api/v1/versions/<名前>.json` の `created_at`

## Terraform (CLI、プロバイダー、モジュール)

- **見分け方**: `*.tf`、`.terraform.lock.hcl`
- **実行環境**: Terraform CLI。上げ先は最新の安定版。版と公開日は `https://api.releases.hashicorp.com/v1/releases/terraform` (`is_prerelease` が付いたものは除く)。**HashiCorp の告知 (discuss.hashicorp.com の Security) を必ず見る** (2026-12 の HCSEC-2026-64 の例。SKILL.md の手順 3)
- **版を決めている場所**: `terraform { required_version }`、`.terraform-version` (tfenv)、`.tool-versions`、CI の `terraform_version`
- **範囲**: `~> 5.0` は 5.x、`~> 5.1.0` は 5.1.x
- **Homebrew**: 標準の `brew install terraform` は 1.5.7 で止まっている。最新は `brew install hashicorp/tap/terraform`

| やること | コマンド |
|---|---|
| 一覧 | プロバイダーごとに Terraform Registry の API (`https://registry.terraform.io/v1/providers/<名前空間>/<名前>/versions`) で最新を見る |
| 範囲の中 | `terraform init -upgrade` (`required_providers` の範囲の中で上がり、`.terraform.lock.hcl` が書き換わる) |
| 1 つを最新に | `required_providers` の範囲を直して `terraform init -upgrade` |
| 監査 | 専用のコマンドは無い。プロバイダーの GitHub Security Advisories と配布元の告知を見る |

- **公開日**: プロバイダーの GitHub の Releases (`gh release view <版> -R <owner/repo>`)
- **ロックファイル**: 複数の OS で使うなら `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` で各 OS の指紋をそろえる。ロックファイルは必ずコミットする
- **チェック**: `terraform fmt -check`、`terraform validate`、`terraform plan` (差分が出ないこと)。**`apply` はしない**
- **プロバイダーのメジャー更新**: 各プロバイダーの upgrade guide (例: AWS の「Version 6 Upgrade Guide」) を読む

## Docker のベースイメージ

- **見分け方**: `Dockerfile`、`compose.yaml`
- **やること**: `FROM` のタグを、その実行環境の上げ先 (上の各節) に合わせる。ダイジェスト (`@sha256:...`) で固定しているなら、新しいタグのダイジェストを `docker buildx imagetools inspect <イメージ>:<タグ>` で取って書き換える
- **公開日**: Docker Hub の API (`https://hub.docker.com/v2/repositories/library/<名前>/tags/<タグ>`) の `last_updated`
- **チェック**: `docker build` が通ること。アプリを起動して動くこと

## GitHub Actions

- **見分け方**: `.github/workflows/*.yml` の `uses:`
- **やること**: 各アクションの最新の Release を `gh release list -R <owner/repo>` で見る。コミットの SHA で固定している (`uses: x/y@<SHA> # v4.1.0`) なら、新しい版のタグの SHA に書き換え、コメントの版も直す
- **注意**: アクションの乗っ取り事件は実際に起きている (2025 年の tj-actions/changed-files など)。手順 3 のインシデントの確認を、アクションごとにも行う
- **チェック**: PR の上で CI が通ること
