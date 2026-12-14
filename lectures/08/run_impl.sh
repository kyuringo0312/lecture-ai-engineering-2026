#!/usr/bin/env bash
# 第8回 宿題（実装）: 足したルールを確かめ，ゲートを通す
set -u
cd "$(git rev-parse --show-toplevel)"; R=lectures/08/results
{
  uv run python -c "from app.gate import check_answer; print('p.52:', check_answer('固定します（第2回・PDF p.52）', ['search_materials'], [], 2, {(2, 52)}))"
  uv run python -c "from app.gate import check_answer; print('p.99:', check_answer('固定します（第2回・PDF p.99）', ['search_materials'], [], 2, {(2, 52)}))"
  uv run pytest -q 2>&1 | tail -n 1
} 2>/dev/null | tee "$R/impl_check.txt"
uv run --with mlflow==3.18.0 python -m app.gate --repeat 3 --name ルールを追加 > "$R/impl_gate.txt" 2>/tmp/i.err; echo "終了コード: $?" >> "$R/impl_gate.txt"
cat "$R/impl_gate.txt"
git add lectures/08; git commit -q -m "第8回: 宿題（実装）の結果"; git push -q; echo IMPL_DONE
