"""第8回: MLflow に記録した 2 つの run を比べ、トレースの検索結果にページ番号があるかを確かめる（画面の代わりに API で読む）。

    uv run --with mlflow==3.18.0 python lectures/08/compare_runs.py STEP1 出典の指示なし
"""
import json
import re
import sys
from pathlib import Path

import mlflow

ROOT = Path(__file__).resolve().parents[2]
mlflow.set_tracking_uri(f"sqlite:///{ROOT / '.cache/mlflow/mlflow.db'}")
exp = mlflow.get_experiment_by_name("lec08-gate")


def latest(name):
    runs = mlflow.search_runs([exp.experiment_id], filter_string=f"tags.mlflow.runName = '{name}'",
                              order_by=["attributes.start_time DESC"], max_results=1, output_format="list")
    return runs[0]


a, b = latest(sys.argv[1]), latest(sys.argv[2])
print(f"## 条件（Parameters）で値が違うもの: {sys.argv[1]} / {sys.argv[2]}")
for key in sorted(set(a.data.params) | set(b.data.params)):
    if a.data.params.get(key) != b.data.params.get(key):
        print(f"- {key}: {a.data.params.get(key)} / {b.data.params.get(key)}")
print("## 結果（Metrics）")
for key in sorted(set(a.data.metrics) | set(b.data.metrics)):
    print(f"- {key}: {a.data.metrics.get(key)} / {b.data.metrics.get(key)}")
print(f"## {sys.argv[2]} のトレース")
for trace in mlflow.search_traces(locations=[exp.experiment_id], run_id=b.info.run_id, return_type="list"):
    print("- trace")
    for span in trace.data.spans:
        line = f"    {span.name}  {(span.end_time_ns - span.start_time_ns) / 1e9:.2f} 秒"
        if "search_materials" in span.name:
            text = json.dumps(span.outputs, ensure_ascii=False).replace("\\", "")
            line += f"  検索結果の (回, ページ): {sorted(set(zip(re.findall(r'\"lecture\": (\d+)', text), re.findall(r'\"page\": (\d+)', text))))}"
        print(line)
