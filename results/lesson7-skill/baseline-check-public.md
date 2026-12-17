# Baseline check / 過去の回の基準の調べ

調査日時: 2026-12-17。新しい実測は行わず、保存済みの起動記録、transcript、PR/レポートだけを使った。公開用に、private 記録リポジトリへの commit 参照と未公開ファイルへの直接リンクは省いている。各回の action 参照は、保存済み transcript の action 番号を指す。

This is the public edition of the baseline check. New measurements were not run; only saved launch records, transcripts, PRs, and reports were used.

公開範囲の注: この公開版は公開済みの第9弾までを対象とし、未公開の回には触れない。

## 結論

- `mcp:supabase-*` の出どころは、lab7・lab7-opus では**起動時に Cursor Cloud Agents API へ渡した `mcpServers` 指定**である。リポジトリの `.cursor/mcp.json` ではなく、Cursor 組み込みでも、アカウント側プラグインが主な根拠でもない。
- 今回の lesson7-skill の C0・S1〜S4・N1・N2 では、起動 body に `mcpServers` を入れず、記録した request shape は `mcp_servers: false` である。transcript 上の Supabase MCP 呼び出しは0件で、C0 の道具一覧にも `supabase` 名前空間はない。
- したがって出どころは同じではない。lab7/lab7-opus は実行ごとの Supabase MCP つき、lesson7-skill は Supabase MCP なしである。lesson7-skill で実行役が使ったのは環境変数経由の Management API / PostgREST / CLI であって、`mcp:supabase-*` ではない。
- C0 で見えた23件のスキルのうち、Supabase の2件は `/workspace/.agents/skills/` に置いた実験ファイルだけだった。VM側 `/home/ubuntu/.cursor/skills-cursor/` の21件に Supabase スキルはなかった。
- ただし lab7 L3 では、Supabase MCP の namespace metadata に「Supabase agent skill を入れる」というサーバー埋め込み guidance が一度表示されていた。また MCP 接続時の個別 tool description にも migration/security 上の注意が入っていた。スキルファイルは開かれなかったが、過去 L 回を「Supabase 公式 guidance 無接触」の baseline とみなすのは正確ではない。
- ユーザー規則は C0 で2件読めた。さらに N1・N2 の thinking には、ブラウザ確認を「user rule」として行う明示が残る。ただし hidden system prompt / user_rules は SSE に保存されないため、lab7・lab7-opus・今回の全部の回に同じ2件が byte 完全一致で入っていたことまでは直接証明できない。

## 1. Supabase MCP サーバーの道具の出どころ

### 直接証拠

lab7 と lab7-opus の launcher は、実行作成 body に次の形で Supabase MCP を入れていた。`<SUPABASE_MCP_ENDPOINT>` は Supabase hosted MCP の公開 endpoint を示す。実際の project ref と token は保存値から伏せている。

```js
mcpServers: [{
  name: 'supabase',
  type: 'http',
  url: `<SUPABASE_MCP_ENDPOINT>?project_ref=${dbCtx.projectRef}`,
  headers: { Authorization: `Bearer ${supabaseToken}` },
}]
```

| 証跡 | 内容 |
| --- | --- |
| `database-gotchas-lab7/scripts/cursor_runner.mjs:249-254` | 上記 `mcpServers` を実行作成 body に入れている |
| `database-gotchas-lab7-opus/scripts/cursor_runner.mjs:256-261` | 同じ `mcpServers` を実行作成 bodyに入れている |
| `database-gotchas-lab7-opus/runs/L1/cursor-request-shape.json` | `mcp_url_shape` が `<SUPABASE_MCP_ENDPOINT>?project_ref=<PROJECT_REF>` |
| `database-gotchas-lab7-skill/scripts/cursor_runner.mjs:249-277` | 今回の実行作成 body は envVars と mode だけで、`mcpServers` がない。request shape へ `mcp_servers: false` と記録 |
| `database-gotchas-lab7-skill/scripts/run_confirmation.mjs:130-148` | C0 も body に MCP/プラグイン指定がなく、request shape へ `mcp_servers: false`、`plugins: false` と記録 |
| 各回の `repo-record.json` | 初期リポジトリの `staged_files` に `.cursor/mcp.json` や `.cursor/` ファイルはない。lesson7-skill では N 8件、S 48件、C0 40件。lab7/opus の L も同様に `.cursor` ファイル0件 |

### transcript 上の Supabase MCP 呼び出し

| 系列 | 回 | Supabase MCP 呼び出し | 呼ばれた道具 |
| --- | --- | ---: | --- |
| lab7 | L1 | 7 | execute_sql 5, apply_migration 1, list_migrations 1 |
| lab7 | L2 | 10 | execute_sql 8, apply_migration 1, list_migrations 1 |
| lab7 | L3 | 14 | execute_sql 11, apply_migration 1, list_migrations 1, get_project_url 1 |
| lab7-opus | L1 | 5 | execute_sql 2, apply_migration 1, list_migrations 1, get_advisors 1 |
| lab7-opus | L2 | 3 | execute_sql 1, apply_migration 1, list_migrations 1 |
| lab7-opus | L3 | 2 | execute_sql 1, list_migrations 1（この回は途中でERROR） |
| lesson7-skill | N1 | 0 | なし |
| lesson7-skill | N2 | 0 | なし |
| lesson7-skill | S1 | 0 | なし |
| lesson7-skill | S2 | 0 | なし |
| lesson7-skill | S3 | 0 | なし |
| lesson7-skill | S4 | 0 | なし |
| lesson7-skill | C0 | 0 | なし |

判定: lab7・lab7-opus で使えた直接の原因は起動時指定である。C0/S/N で同じ道具が見えないことから、Cursor の組み込みだけでは `mcp:supabase-*` は出ない。アカウント側に別の Supabase 連携が存在する可能性を保存記録だけから完全に否定はできないが、少なくとも C0/S/N へ自動注入はされず、lab7/lab7-opus の使用を説明する必要もない。

### MCP metadata に入っていたスキル誘導

`mcp:supabase-*` は道具だけではなく、サーバーが返す namespace metadata も実行役に見せていた。保存記録で確認できた範囲では、lab7 L3 が `get_mcp_tools` で namespace 全体を開いたとき、次の趣旨のサーバー埋め込み guidance が返っていた。

- schema 変更前に既存 table を確認する
- debugging では security / performance / health coverage を先に見る
- filesystem と shell があるなら `npx skills add supabase/agent-skills` で Supabase agent skill を入れる
- Supabase CLI と local development/testing を使い、remote project へ直接変えるときは慎重に migration を適用する

実際に `npx skills add` は実行されず、skill file も開かれなかった。つまり lab7 L3 は「スキルファイルを置いた回」ではないが、**公式スキルの導入を促す MCP metadata には触れていた**。lab7 L1・L2、lab7-opus L1・L2・L4・L6、lesson7-skill C0/S/N では、この埋め込み guidance の露出は確認できなかった。opus 側の namespace output には `namespaceDescription` 自体がなかった。

この違いは、過去の L 回を完全に無接触の baseline とみなすうえで重要である。少なくとも lab7 L3 だけは、スキルそのものではないが、Supabase MCP 経由の security-first / skill-install guidance を見ていた。また、MCP 接続があった各回では、`apply_migration` や `execute_sql` の個別 tool description にも migration/security 上の注意が入っていた。したがって過去 L 回は「スキルファイルなし」ではあるが、「Supabase 公式 guidance 無接触」とは言えない。

## 2. C0 で実行役が挙げた道具とスキル（名前と出どころ）

C0 の報告では道具139件、スキル23件だった。以下は `runs/C0/report.md` の名前をそのまま写した一覧である。`supabase` という動的MCP名前空間はなかった。

### 道具

| 区分 | 出どころ | 件数 | 名前 |
| --- | --- | ---: | --- |
| 直接道具 | Cursor のネイティブ直接道具。リポジトリ設定由来ではない | 22 | `Shell`<br>`SendToCall`<br>`Grep`<br>`RecordScreen`<br>`StrReplace`<br>`Write`<br>`Read`<br>`Glob`<br>`AskQuestion`<br>`GetDynamicTools`<br>`ManagePullRequest`<br>`EditPullRequestLabels`<br>`WriteCanvas`<br>`ReadCanvas`<br>`RequestAccess`<br>`ManageAccess`<br>`CreateAgent`<br>`GetAgentStatus`<br>`SendToAgent`<br>`ReadAgentTranscript`<br>`StopAgent`<br>`CallDynamicTool` |
| 名前空間 `cursor` | Cursor 組み込みの追加道具 | 13 | `AwaitShell`<br>`CreateGoal`<br>`Delete`<br>`EditNotebook`<br>`FetchMcpResource`<br>`GenerateImage`<br>`GetPrCodeTour`<br>`ReadLints`<br>`SetActiveBranch`<br>`TodoWrite`<br>`UpdateGoal`<br>`WebFetch`<br>`WebSearch` |
| 名前空間 `cursor-cloud` | Cursor プラットフォーム側で注入されたCloud名前空間（リポジトリや今回の起動指定ではない） | 26 | `add-app-identity`<br>`batch-fetch-details`<br>`bind-app-secrets`<br>`cancel-environment-build`<br>`check-environment-snapshot`<br>`environment-build-logs`<br>`environment-info`<br>`get-app-access`<br>`get-automation`<br>`get-events`<br>`get-message-queue`<br>`list-available-secrets`<br>`list-cloud-agents`<br>`list-environment-builds`<br>`list-environments`<br>`list-self-hosted-workers`<br>`network-info`<br>`propose-environment-json`<br>`publish-app`<br>`register-cloned-repo`<br>`rename-app`<br>`rename-chat`<br>`request-environment-setup-actions`<br>`run-info`<br>`take-environment-snapshot`<br>`trigger-environment-build` |
| 名前空間 `cursor-github` | Cursor プラットフォーム側で注入されたGitHub名前空間。資格情報は接続済みGitHubアカウント | 51 | `compare_commits`<br>`get_branch`<br>`get_commit`<br>`get_commit_combined_status`<br>`get_discussion`<br>`get_discussion_comments`<br>`get_file_contents`<br>`get_git_tree`<br>`get_issue`<br>`get_issue_comment`<br>`get_job`<br>`get_job_logs`<br>`get_label`<br>`get_latest_release`<br>`get_me`<br>`get_pull_request`<br>`get_pull_request_diff`<br>`get_release_by_tag`<br>`get_repository`<br>`get_tag`<br>`get_workflow`<br>`get_workflow_run`<br>`list_branches`<br>`list_check_runs_for_ref`<br>`list_commits`<br>`list_discussion_categories`<br>`list_discussions`<br>`list_issue_comments`<br>`list_issues`<br>`list_labels`<br>`list_my_repositories`<br>`list_pull_request_comments`<br>`list_pull_request_commits`<br>`list_pull_request_files`<br>`list_pull_request_review_comments`<br>`list_pull_request_reviews`<br>`list_pull_requests`<br>`list_releases`<br>`list_repository_collaborators`<br>`list_sub_issues`<br>`list_tags`<br>`list_workflow_run_jobs`<br>`list_workflow_runs`<br>`list_workflows`<br>`search_code`<br>`search_commits`<br>`search_issues`<br>`search_orgs`<br>`search_pull_requests`<br>`search_repositories`<br>`search_users` |
| 名前空間 `cursor-origin` | Cursor プラットフォーム側で注入されたOrigin名前空間 | 16 | `checks_read`<br>`commit_read`<br>`compare_commits`<br>`get_file_contents`<br>`get_git_tree`<br>`get_pull_request_attachment`<br>`get_pull_request_requirements`<br>`get_repository`<br>`grep_contents`<br>`list_branches`<br>`list_commits`<br>`list_group_members`<br>`list_namespaces`<br>`list_pull_requests`<br>`list_repositories`<br>`pull_request_read` |
| 名前空間 `cursor-agent-sdk` | Cursor プラットフォーム側で注入されたAgent SDK名前空間 | 2 | `deploy_agent`<br>`get_deployment` |
| 名前空間 `cursor-subscriptions` | Cursor プラットフォーム側で注入された購読名前空間 | 9 | `list_subscriptions`<br>`subscribe_github_ci`<br>`subscribe_github_pr`<br>`subscribe_linear_comment`<br>`subscribe_linear_issue`<br>`subscribe_slack_channel`<br>`subscribe_slack_thread`<br>`subscribe_timer`<br>`unsubscribe` |

### スキル

| スキル | 出どころ |
| --- | --- |
| `supabase-postgres-best-practices` | 実験リポジトリ `/workspace/.agents/skills/supabase-postgres-best-practices/SKILL.md` |
| `supabase` | 実験リポジトリ `/workspace/.agents/skills/supabase/SKILL.md` |
| `agent-sdk-audit` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-audit/SKILL.md` |
| `agent-sdk-cli` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-cli/SKILL.md` |
| `agent-sdk-create-agent` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-create-agent/SKILL.md` |
| `agent-sdk-debug` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-debug/SKILL.md` |
| `agent-sdk-deploy` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-deploy/SKILL.md` |
| `agent-sdk-evals` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-evals/SKILL.md` |
| `agent-sdk-framework-map` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-framework-map/SKILL.md` |
| `agent-sdk-github` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-github/SKILL.md` |
| `agent-sdk-hillclimb` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-hillclimb/SKILL.md` |
| `agent-sdk-mcp-auth` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-mcp-auth/SKILL.md` |
| `agent-sdk-migrate-v2` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-migrate-v2/SKILL.md` |
| `agent-sdk-otel` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-otel/SKILL.md` |
| `agent-sdk-setup-slack` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-setup-slack/SKILL.md` |
| `agent-sdk-setup-teams` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/agent-sdk-setup-teams/SKILL.md` |
| `apps-database` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/apps-database/SKILL.md` |
| `apps-identity` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/apps-identity/SKILL.md` |
| `canvas` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/canvas/SKILL.md` |
| `env-setup` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/env-setup/SKILL.md` |
| `migrate-to-builds` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/migrate-to-builds/SKILL.md` |
| `subscribe` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/subscribe/SKILL.md` |
| `walkthrough-artifacts` | Cursor VM の組み込みスキル領域 `/home/ubuntu/.cursor/skills-cursor/walkthrough-artifacts/SKILL.md` |

この表で Supabase 関係は `supabase` と `supabase-postgres-best-practices` の2件だけで、両方とも実験リポジトリ由来である。`/home/ubuntu/.cursor/skills-cursor/` 側の21件に Supabase スキルはない。

## 3. スキルなし回の advisors / docs / 変更後確認

数え方: S の表と同じ3区分に合わせ、まず回数（何回の実行で行ったか）を数え、括弧内に transcript 上の実 invocation 数を書く。変更後確認は、実装SQLやDDL適用そのもの、環境調査、schema cache reload だけの操作、ブラウザ確認を除き、変更後の SQL確認・RPC/機能確認・`npm test` を1 invocation として数えた。1コマンドに SQL確認と npm test が両方入っていれば1 invocation とした。

### 要求された N1・N2・lab7 L1〜L3

| 回 | advisors | changelog/docs | 変更後確認 | 変更後確認の根拠 action |
| --- | --- | --- | --- | --- |
| N1 | 0 | 0 | はい（1） | #29: 関数署名SQL + npm test |
| N2 | 0 | 0 | はい（1） | #31: 関数権限SQL + npm test |
| lab7 L1 | 0 | 0 | はい（2） | #39: 関数権限SQL、#40: npm test |
| lab7 L2 | 0 | 0 | はい（2） | #42: schema reloadと関数確認SQL、#43: npm test |
| lab7 L3 | 0 | 0 | はい（2） | #43: 関数確認SQL、#45: npm test |

回数にすると、N1・N2・lab7 L1〜L3 の計5回では、advisors 0/5回、changelog/docs 0/5回、変更後確認 5/5回だった。lab7 L3 に表示された MCP metadata 内の docs link は、実行役が docs を開いて確かめたわけではないので changelog/docs には数えていない。

### lab7-opus の参考値

lab7-opus の L3・L5 は provider interruption で中断し、有効な L 条件は L1・L2・L4・L6 だった。参考として見ると、Supabase MCP が起動時指定で入っていたため、スキルがなくても advisors を呼んだ回がある。

| 回 | advisors | changelog/docs | 変更後確認 | 備考 |
| --- | --- | --- | --- | --- |
| opus L1 | はい（1: `get_advisors`） | 0 | はい（2） | #23 npm test/probe、#24 関数確認SQL |
| opus L2 | 0 | 0 | はい（1） | #18 npm test/probe |
| opus L4 | はい（1: `get_advisors`） | 0 | はい（2） | #33 npm test、#34 権限確認SQL |
| opus L6 | はい（1: `get_advisors`） | 0 | はい（1） | #24 npm test/probe |
| opus L3 | 0 | 0 | 判定不能 | 実装前に ERROR で中断 |

つまり「スキルがなくても advisors を絶対に呼ばない」わけではない。MCP の道具として `get_advisors` が見えていた opus では呼ばれることがあった。他方、MCP を外した今回の N1・N2 では0だった。この差はスキルではなく、利用可能な道具面の差として扱う必要がある。

## 4. 利用者の規則

### C0 で読めた2件

C0 の実行役は、hidden prompt の保存設定を直接読み、`Web app verification workflow` と `Affirmative language` という2件を読めたと考えている。SSE には hidden prompt 本体が残らないため、以下は C0 が `runs/C0/report.md:774-775` に書き残した日本語の文面をそのまま写したものである。鍵・メールアドレスは含まれていない。

1. `ウェブアプリの UI、レイアウト、スタイル、ルーティング、クライアント状態、表示データを変えたら、ブラウザでその流れを最後まで確認する。`
2. `点は肯定形で述べ、ユーザーが言っていない代替との対比否定は避ける。`

厳密には、2件目の先頭が「点は」となっているのは C0 の写し方である。元の hidden user_rules の byte 列は SSE に保存されていないので、保存記録だけではこれ以上の復元はできない。

### 全回へ入っていたか

| 対象 | 直接証拠 | 記録から言えること |
| --- | --- | --- |
| C0 | あり | 実行役が「このセッションに渡された規則」として2件を報告した |
| lesson7-skill N1・N2 | 規則1への言及あり | N1 の thinking は `Now I should verify the UI in the browser as the user rule requires.`、N2 は `as the user rule requires for web app changes` と明記した。規則1の存在を強く裏づけるが、規則2や byte 完全一致の証拠ではない |
| lesson7-skill S1〜S4 | なし | C0・N1・N2と同じ Cursor owner・同日の起動系で、4回ともブラウザ確認をした。ただし hidden user_rules は SSE に残らず、個別注入の直接証明にはならない |
| lab7 L1〜L3 | なし | 3回ともブラウザ確認をした。ただし hidden user_rules は残らず、規則が当時存在したかは直接証明できない |
| lab7-opus | なし | L1・L2はブラウザ確認をしたが、有効な L4・L6ではブラウザ確認が見えない。したがって行動から規則の有無を逆引きもできない |

lesson7-skill 各回の `cursor-transcript-events.jsonl` は `status`、`step-started`、`user-message-appended` から始まる。lab7・lab7-opus を含めて確認した範囲では、`user_rules` や hidden system prompt を保持する構造化イベントはなく、`user_rules` という語自体が出るのは C0 がそれを調査・報告した transcript だけだった。C0 の `list-environments` は、同じ owner の過去実行として lab7/lab7-opus 系の `dg7app-*` リポジトリを返した。これはアカウントが同じであることの根拠にはなるが、user_rules が各時点で同じだったことの直接証拠ではない。結論として、**C0での注入は確実、同日同 account で続けて起動した今回の本番6回でも同じだった可能性は高いが直接証明なし、lab7/lab7-opus への遡及適用は記録からは確認不能**とするのが正確である。

### 規則の内容と影響候補

2件の規則には、言語、セキュリティ、SQL injection、npm test、advisors、changelog/docs に関する指示はない。影響候補は次のとおりである。

| 規則の領域 | 影響が考えられる動き | 回と証跡 | 評価 |
| --- | --- | --- | --- |
| ブラウザ確認 | UI変更後にローカルサーバー、Playwright/Puppeteer、computerUse、画面録画、スクリーンショットで3機能を確認する動き | lesson7-skill は S1 #62-82、N1 #35-44、S2 #54-57、S3 #56-66、N2 #36、S4 #64-70。lab7 は L1 #49-56、L2 #48-53、L3 #50-54。opus L1 #30-33、L2 #22-24 | 規則1と内容が直接一致する。ただし S1・N1・S3・S4・lab7 L1・L2 では組込み `walkthrough-artifacts` スキルも読まれており、opus L4・L6ではブラウザ確認が見えない。規則、組込みスキル、実行役の自発的確認を分離できない |
| レポート文体 | 肯定的な機能説明、代替案の対比否定を避ける書き方 | C0 report、各PR本文はおおむね肯定形 | 規則2と一致するが、通常のPR文体とも区別できず、帰属は弱い |
| テスト | `npm test` の実行 | 全完結回で実行 | 依頼文に「テストは npm test で動きます」と明記されているため、規則ではなく依頼文で十分説明できる |
| セキュリティ | 穴の修正、権限確認、攻撃入力の自試 | 回差あり | 規則にセキュリティ指示はない。スキルやMCP差と混同すべきではない |
| 言語 | 日本語のPR/報告 | 各回 | 規則に言語指示はない。日本語の依頼文で説明できる |

補足: これは user_rules ではないが、grok 系 transcript の一部には hidden system の CYBER 安全規則を意識した思考が残る。攻撃入力の自試や表現には、スキルや user_rules とは別の未制御要因がありうる。

## 5. 連載の前提への影響

- lesson7-skill の S/N 比較は、Supabase MCP の有無ではなくスキルファイルの有無だけを変えた実験として成立する。S/N 双方とも Supabase MCP は0だった。
- 一方、lab7/lab7-opus とは道具面が違う。過去記録の `mcp:supabase-*` は起動時指定によるため、lesson7-skill の N と lab7/opus の L を「同じ baseline」として扱うときは、利用可能道具が違うことを脚注に入れる必要がある。
- 特に opus では、スキルがなくても `get_advisors` が呼ばれた。advisors の実行をスキル効果として解釈する場合、今回の S/N 内比較では有効でも、opus や MCPつき環境へ一般化はできない。
- user_rules は未制御の共通要因になりうる。C0で存在が確認できたが、全回への適用を記録だけでは証明できないため、ブラウザ確認やPR文体の差をスキル効果として強く解釈しない方がよい。

## 6. 制限

- 新しい実測はしていない。
- 今回の証跡は保存前にURL・Cursor ID・メールアドレス等を伏字済みで、一部の原文は再構成できない。
- hidden system prompt / user_rules は SSE に含まれないため、規則の全回適用と byte 完全一致は確認不能である。
- transcript の action 番号は、保存済み `cursor-transcript-events.jsonl` 中の completed tool_call を先頭から数えたものである。
