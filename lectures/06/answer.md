# 第6回 解答

モデルは既定の `gemini-3.5-flash-lite` で，すべての実行が通った．実行は [run_lec06.sh](run_lec06.sh) にまとめ，出力は [results/](results/) に残した．STEP 1・2 は，講座の初期状態の設定ファイルとサーバー（用語集サーバーだけ・`search_glossary` だけ公開）に戻して実行した．

## 演習

- STEP 1 のツールの名前：`glossary_search_glossary`（`app.agent --list-tools` の方は `search_materials` など第5回までのツール）
- STEP 2 の [tool call]：`glossary_search_glossary({'query': '3レベル'})`（モデル応答 2 回，入力 715 トークン）
- STEP 3 の [tool call]：`fetch_fetch({'url': 'https://modelcontextprotocol.io/'})`（モデル応答 2 回，入力 2,230 トークン）
- STEP 4 の [tool call]：
  - `aws_aws___search_documentation({'search_phrase': 'Amazon S3 バージョニング 概要', 'topics': ['general']})`
  - `aws_aws___search_documentation({'search_phrase': 'Using versioning in S3 buckets', 'topics': ['general']})`
  - （モデル応答 3 回，入力 11,153 トークン）
- 気づき・疑問：
  - `aws` を足すと，ツールが 2 個から 7 個に増えた（`search_documentation`・`read_documentation`・`list_regions`・`get_regional_availability`・`retrieve_skill`）．設定 1 行で，説明文を読んでいない 5 個のツールがモデルに渡る．
  - STEP 4 では，日本語の検索語で関係の薄い結果（S3 のメタデータの照会）が返り，モデルが英語の検索語で検索し直した．外部のツールは，説明文だけでなく「どの言語で引くとよいか」も利用側からは見えにくい．
  - 入力トークンは STEP 2 の 715 から STEP 4 の 11,153 に増えた．ツールの説明文と，検索結果の本文がそのまま入力になるためである．

## 宿題

基礎・実装・発展のすべてに取り組んだ．

### 基礎：`get_lecture_summary` を公開する

- やったこと：[app/mcp_server.py](../../app/mcp_server.py) に `server.tool()(tools.get_lecture_summary)` を 1 行足した．エージェント側（`app/mcp_servers.json`・`app/mcp_agent.py`）は変えていない．
- 結果：一覧に `glossary_get_lecture_summary` が増えた（[results/hw_tools.txt](results/hw_tools.txt)）．「第2回では何を学びますか？」では `glossary_get_lecture_summary({'lecture': 2})` が呼ばれ，第2回の要点（事前学習と FT の違い，SFT，PEFT と LoRA，Colab の演習）で答えた．`uv run pytest -q` は 39 件すべて通った．
- 気づき・疑問：エージェントは起動のたびにサーバーへツールの一覧を問い合わせるので，サーバー側の 1 行だけで使えるツールが増える．便利な反面，サーバーの更新でモデルに渡るツールが利用側の知らないうちに変わる．STEP 3 で版を固定する理由がよく分かった．

### 実装：`make_quiz` を公開し，範囲外の回を分かりやすく返す

- やったこと：
  - 第3回で作った `make_quiz` を `app/mcp_server.py` で公開した．
  - [app/tools.py](../../app/tools.py) の `make_quiz` で，講座にない回（1〜13 以外）のときは「第99回はありません．この講座は第1回〜第13回です．1〜13 の回を指定してください．」を `return` で返すようにした．講座にはあるが用語集に用語がない回（例：第12回）は，これまでどおり「用語集にありません」と返す．テストは [tests/test_lec03.py](../../tests/test_lec03.py) に足した．
  - 比較のため，同じメッセージを `raise ValueError(...)` にした場合も一時的に試した（コミットはしていない）．
- 結果（質問「第99回のクイズを作って」）：

| 返し方 | trace の表示 | モデルの回答 |
|---|---|---|
| `return` | `[tool return] glossary_make_quiz -> 第99回はありません。この講座は第1回〜第13回です。…` | 「第99回はありません．この講座は第1回〜第13回までの構成です．どの回のクイズを出すか指定していただけますか？」 |
| `raise` | `[tool error] glossary_make_quiz -> Error executing tool make_quiz` | 「第99回はカリキュラムに存在しないため作成できません．第1回〜第N回などの回を指定してください」 |

  正常な「第2回のクイズを作って」では `glossary_make_quiz({'lecture': 2})` が呼ばれ，第2回の用語から出題した．
- 気づき・疑問：`raise` にすると，MCP サーバーは例外の中身を返さず，「Error executing tool make_quiz」だけがモデルに届いた．モデルは範囲を知らないまま「第1回〜第N回」とあいまいに言い直した．`return` なら，範囲と次に何をすればよいかがそのまま伝わり，回答もそれに沿った．MCP 越しでは，モデルに伝えたい失敗は例外ではなく戻り値の文章で返すべきである．

### 発展：Claude Code の MCP の設定方法を調べる

- 調べたソフトウェア：Claude Code（自分で使っているため）
- 調べた日付：2026-11-28
- 参照した公式ドキュメント：https://code.claude.com/docs/en/mcp

| 調べること | Claude Code | 演習の `app/mcp_servers.json` |
|---|---|---|
| 設定を書く場所 | `claude mcp add` で登録する．local（既定）と user は `~/.claude.json`，project はプロジェクト直下の `.mcp.json` | リポジトリ内の `app/mcp_servers.json` を，`app/mcp_agent.py` が読む |
| コマンドで起動する書き方 | `claude mcp add <name> -- <command> [args...]`（`--` の後ろがサーバーのコマンド）．JSON では `"command"`・`"args"`・`"env"`．`type` がなければ stdio | `"command": "uv", "args": [...]` |
| URL で接続する書き方 | `claude mcp add --transport http <name> <url>`．JSON では `"type": "http", "url": "..."`．認証は `--header` か `"headers"` | `"url": "https://..."` だけ（`type` はない） |
| 有効になる範囲 | local と project は今のプロジェクトだけ，user はすべてのプロジェクト．project の `.mcp.json` のサーバーは，対話セッションでは使う前に承認を求められる | このリポジトリのエージェントだけ |

- 違い：
  - 形式（`"mcpServers"` の下にサーバー名ごとに `command`／`args`／`url` を書く）はほぼ同じである．演習の設定は，ほとんどそのまま `.mcp.json` に移せる．
  - 大きな違いは 2 つある．1 つ目は，Claude Code では URL の接続に `"type": "http"` を明示する必要があること（`url` だけで `type` がないと設定の誤りになる）．演習のエージェントは `url` があれば接続方式を自分で決めている．2 つ目は，Claude Code には範囲（local／project／user）と承認の仕組みがあること．リポジトリに置いた `.mcp.json` は他人のサーバーを起動しうるので，使う前に承認させている．演習の設定ファイルには，この「承認」の段階がない．
  - `.mcp.json` では `${VAR}` や `${VAR:-既定値}` で環境変数を展開でき，API キーなどをファイルに直接書かずに済む．
- 気づき・疑問：演習の補足にあった「信頼できるサーバーか」の確認を，Claude Code は project の範囲の承認という仕組みで利用者に求めている．自分でエージェントを作るときも，設定ファイルを読んだだけでサーバーを起動するのではなく，初回だけ確認を挟むのがよいと思った．
