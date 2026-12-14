#!/usr/bin/env bash
# 第8回: 演習 STEP 1〜3 と宿題（基礎）をまとめて実行し，lectures/08/results/ に残す
set -u
cd "$(git rev-parse --show-toplevel)"
R=lectures/08/results; mkdir -p "$R"
uv sync --frozen -q
gate() {  # gate <保存名> <引数...>  モデルの混雑などで止まった（終了コード 2 など）ときだけやり直す
  out=$1; shift
  for try in 1 2 3; do
    uv run --with mlflow==3.18.0 python -m app.gate "$@" > "$R/$out.txt" 2> /tmp/gate.err; code=$?
    echo "終了コード: $code" >> "$R/$out.txt"
    grep -q '^\[判定\]' "$R/$out.txt" && break
    tail -n 3 /tmp/gate.err; sleep 20
  done
  echo "== $out"; grep -E '→|^\[判定\]|^終了' "$R/$out.txt"
}
save() { git add lectures/08; git commit -q -m "第8回: $1" && git push -q; }
gate step1 --name STEP1
sed -i '/^- 根拠ごとに「第N回・PDF p.N」を付ける。資料に記載された例・誤答・過去の仕様を区別する。$/d' app/agent.py
git diff -U0 app/agent.py > "$R/step2_diff.txt"; cat "$R/step2_diff.txt"
uv run pytest -q 2>&1 | tail -n 1 | tee "$R/step2_pytest.txt"
gate step2 --name 出典の指示なし
git restore app/agent.py
gate step3 --name 元に戻した
uv run --with mlflow==3.18.0 python lectures/08/compare_runs.py STEP1 出典の指示なし > "$R/step2_compare.txt" 2>/tmp/cmp.err || tail -n 5 /tmp/cmp.err | tee -a "$R/step2_compare.txt"
save "演習 STEP 1〜3 の結果"; echo EXERCISE_DONE
AIE_MODEL=gemini-3.1-flash-lite gate basic_fallback --repeat 3 --name 予備モデル
uv run --with mlflow==3.18.0 python lectures/08/compare_runs.py STEP1 予備モデル 2>/dev/null | sed '/のトレース/,$d' > "$R/basic_compare.txt"
save "宿題（基礎）の結果"; echo BASIC_DONE
