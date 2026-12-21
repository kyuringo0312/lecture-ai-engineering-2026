"""第9回: questions.jsonl の質問を open-quri の demo-api に 1 問ずつ新しいスレッドで送る（画面と同じ /v1/chat を使う）。

    python3 ask.py <demo-api の URL> <その demo-api の traces.jsonl> [q01 q05 ...]
エラー（429・503 など）はトレースが残らないので、待ってから送り直す。すでにトレースがある質問は飛ばす。
"""
import json
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

url, traces = sys.argv[1], Path(sys.argv[2])
only = set(sys.argv[3:])
cases = [json.loads(line) for line in (Path(__file__).parent / "questions.jsonl").read_text(encoding="utf-8").splitlines()]
INTERVAL = 20  # 1 問でモデルを 2〜5 回呼ぶ。毎分 15 回の上限に収まる間隔にする


def rows():
    return [json.loads(line) for line in traces.read_text(encoding="utf-8").splitlines()] if traces.exists() else []


for case in cases:
    if only and case["id"] not in only:
        continue
    if not only and any(r["question"] == case["question"] for r in rows()):
        continue
    for attempt in range(1, 7):
        before, started = len(rows()), time.time()
        body = {"message": case["question"], "request_token": str(uuid.uuid4())}  # 画面の既定（すべてのコース）と同じ
        request = urllib.request.Request(url + "/v1/chat", json.dumps(body).encode(), {"Content-Type": "application/json"})
        try:
            text = urllib.request.urlopen(request, timeout=180).read().decode("utf-8", "replace")
        except (urllib.error.URLError, TimeoutError) as e:
            text = repr(e)
        new = rows()[before:]
        if new:
            t = new[-1]
            print(case["id"], f"{t['elapsed_s']:.1f}秒", t["usage"], (t["answer_basis"] or {}).get("answer_type"), flush=True)
            time.sleep(max(0, INTERVAL - (time.time() - started)))
            break
        print(case["id"], f"失敗 {attempt} 回目:", text[-200:].replace("\n", " "), flush=True)
        time.sleep(40)
