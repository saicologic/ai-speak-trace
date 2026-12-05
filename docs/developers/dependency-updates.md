# 依存の更新と Audit

依存パッケージの脆弱性を調べる Audit の仕組みと、`main` に脆弱性が残って PR が赤くなったときの直し方・PR の流し直し方をまとめます。

## Audit の仕組み

`.github/workflows/audit.yml` が、次の lockfile を調べます。

| 対象 | 調べ方 | 落ちる条件 |
|---|---|---|
| `backend`・`frontend`・ルート（Tauri CLI）の `package-lock.json` | `npm audit --audit-level=high` | high 以上の脆弱性が1件でもある（moderate 以下では落ちない） |
| `src-tauri/Cargo.lock` | `cargo audit`（RustSec のデータベース） | vulnerability が1件でもある（unmaintained・unsound・yanked の warning では落ちない） |

- lockfile か `audit.yml` を変えた PR（`main`・`release/*` 宛て）と、毎週月曜 9:00（日本時間）の定期の実行で動きます
- PR で動くときも、変えた lockfile だけでなく、3つの `package-lock.json` と `Cargo.lock` をすべて調べます
- 必須チェックではありません

## `main` に脆弱性が残ったとき

新しい脆弱性が公開されると、`main` の lockfile が古いままでも Audit が落ちます。このとき、lockfile を変えた PR（Dependabot の PR を含む）は、その PR の変更と関係なく、すべて赤くなります。直す順番は次のとおりです。

1. `main` の lockfile の脆弱性を直す PR を出してマージする
2. ほかの PR を、今の `main` と合わせて CI を流し直す

### 1. `main` の lockfile を直す

- `package.json` の依存の範囲は変えず、lockfile だけを更新します
- `npm audit fix` は使いません。moderate の脆弱性まで避けようとして、関係のないパッケージの版を下げることがあるためです（`jest` やそのメジャーの依存が古い版に戻ったことがあります）。直したいパッケージだけを `npm update <パッケージ名>` で上げます
- 間接の依存で、使っている側の版の範囲では直った版に上げられないときは、`backend/package.json` の `overrides` で版を決めます。メジャーを上げるときは、使っている側の呼び出し方が変わらないかを確かめ、使っている側が直った版を求めるようになったら `overrides` を外します
- Rust は `cargo update -p <クレート名>` で、そのクレートだけを上げます
- `npm install`・`npm update`・`cargo update` は、開発者が自分のターミナルで流します（[Claude Code のサンドボックス](claude-code-sandbox.md)）
- 更新の後に lockfile の差分を読み、上げたパッケージ以外の版が変わっていないかを確かめます

### 2. ほかの PR を流し直す

PR の CI は、PR のブランチに `main` を合わせたコミットで動きます。`main` が進んでも、ほかの PR の CI は自動では流れ直しません。失敗した run を Re-run しても、前と同じコミットで流れるため、赤のままです。新しいコミットを PR のブランチに入れて、CI を流し直します。

| PR | 流し直し方 |
|---|---|
| `fix/*`・`feature/*` | `main` をブランチにマージして push する |
| Dependabot の PR | PR の画面の「Update branch」を押す（下を参照） |

lockfile が衝突したときは、どちらかの側をそのまま選ばずに、PR のブランチの lockfile を使い、`npm install`（`overrides` を反映）と、`main` で上げたパッケージの `npm update` をし直します。`main` の lockfile を選ぶと PR の更新が消え、PR の lockfile を選ぶと脆弱な版が戻ります。

#### Dependabot の PR の「Update branch」

PR の「Conversation」タブのいちばん下（マージのボタンの枠）の「Update branch」を押すと、`main` がブランチに入り、すぐに CI が流れます。

- このボタンは、リポジトリの設定「Always suggest updating pull request branches」が有効なときに出ます（`main` のルールで、マージの前にブランチを最新にすることを必須にしていないため）。設定の場所: リポジトリの **Settings → General → Pull Requests**
  - この設定は、PR の画面にボタンを出すだけで、マージの条件は変えません
  - 参考: [Managing suggestions to update pull request branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-suggestions-to-update-pull-request-branches)
- 押した後は、Dependabot がその PR を rebase しなくなります（人がブランチにコミットを足したため）。緑になったらそのままマージします
- Dependabot は、衝突した PR だけを自分で rebase します。`main` が進んでも衝突しない PR は、そのままです
- `@dependabot rebase` のコメントでも rebase を頼めますが、Dependabot が混んでいると、すぐには動かないことがあります（受け付けると、コメントに 👍 が付きます）。参考: [Dependabot pull request comment commands](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-pull-request-comment-commands)
- CodeRabbit は Dependabot の PR のレビューを飛ばすため、流し直しでレビューの枠は使いません

#### `main` を取り込んでも赤のままの PR

メジャーの版上げで、コードやテストを直す必要がある Dependabot の PR は、`main` を取り込んでもテストが落ちたままです。`fix/*` のブランチで版上げとコードの修正を一緒に出し、マージすると、Dependabot は元の PR を自分で閉じます（`main` の版がもう上がっているため）。
