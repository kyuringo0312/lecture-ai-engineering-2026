#!/usr/bin/env bash
# 第6回: 演習（STEP 1〜4）と宿題（基礎・実装）の実行をまとめて行い，lectures/06/results/ に残す
#   bash lectures/06/run_lec06.sh
set -u
R=lectures/06/results
mkdir -p "$R"
FILTER='Logfire\|OpenTelemetry\|goes away'
lt() { uv run python -m app.mcp_agent --list-tools 2>&1 | grep -v "$FILTER" > "$R/$1.txt"; head -n 4 "$R/$1.txt"; }
ask() {  # ask <名前> <質問>  [usage] が出るまで最大 4 回
  name=$1; shift
  for try in 1 2 3 4; do
    grep -q '^\[usage\]' "$R/$name.txt" 2>/dev/null && break
    echo "===== $name (try $try)"
    uv run python -m app.mcp_agent --trace "$@" < /dev/null 2>&1 | grep -v "$FILTER" > "$R/$name.txt"
    grep '^\[tool\|^\[usage\]' "$R/$name.txt" | cut -c1-160
    grep -q '^\[usage\]' "$R/$name.txt" || sleep 60
  done
  sleep 5
}
uv sync --frozen -q
# 混雑で既定モデルが使えないときは，第4・5回と同じ gemini-3.1-flash-lite にそろえる
if uv run python -m app.mcp_agent "LoRAとは？" < /dev/null 2>&1 | grep -q '503\|混み合'; then export AIE_MODEL=gemini-3.1-flash-lite; fi
echo "MODEL=${AIE_MODEL:-default}" | tee "$R/model.txt"

# ---- 演習: STEP 1・2 は講座の初期状態（用語集サーバーだけ・search_glossary だけ公開）で行う
git show e997c18:app/mcp_servers.json > app/mcp_servers.json  # e997c18 = 第6回の更新を取り込んだ直後
git show e997c18:app/mcp_server.py > app/mcp_server.py
uv run python -m app.agent --list-tools 2>&1 | grep -v "$FILTER" > "$R/step1_agent_tools.txt"
lt step1_mcp_tools
ask step2 "AIE2026の講座の宿題にある「3レベル」とは何ですか？"
# STEP 3: fetch を足す
python3 - <<'PY'
import json; p="app/mcp_servers.json"; c=json.load(open(p))
c["mcpServers"]["fetch"]={"command":"uvx","args":["mcp-server-fetch==2026.11.11","--no-readability-js"]}
json.dump(c,open(p,"w"),indent=2)
PY
lt step3_tools
ask step3 "https://modelcontextprotocol.io/ の冒頭を日本語で3行に要約して"
# STEP 4: aws を足す（コミット済みの設定と同じ）
git checkout -q -- app/mcp_servers.json
lt step4_tools
ask step4 "AWSのドキュメントを検索して、Amazon S3 のバージョニングを2行で説明して"

# ---- 宿題: サーバー側（app/mcp_server.py）だけを戻す．エージェント側は変えない
git checkout -q -- app/mcp_server.py
git status --short app/ | tee "$R/hw_git_status.txt"
lt hw_tools
ask basic_q "第2回では何を学びますか？"
ask impl_ok "第2回のクイズを作って"
ask impl_return "第99回のクイズを作って"
# 比較: 範囲外を例外（raise）にしたとき
sed -i 's/^        return f"第{lecture}回はありません。/        raise ValueError(f"第{lecture}回はありません。/; s/回を指定してください。"$/回を指定してください。")/' app/tools.py
grep -n 'raise ValueError(f"第' app/tools.py
ask impl_raise "第99回のクイズを作って"
git checkout -q -- app/tools.py
uv run pytest -q 2>&1 | tail -n 3 | tee "$R/pytest.txt"

git add lectures/06
git commit -q -m "第6回: 演習・宿題の実行結果" && git push -q
git status --short app/; echo ALL_DONE
