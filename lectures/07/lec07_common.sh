# 第7回: 各スクリプトで共通に使う設定（source して使う）
# 表示を answer.md や results/ に残す前に，アカウント ID・メールアドレス・公開 URL の ID を伏せる
export AWS_PROFILE=lecture-practical-ai-engineering
ROOT=$(git rev-parse --show-toplevel)
R=$ROOT/lectures/07/results
TF=$ROOT/simplechat/terraform
mkdir -p "$R"
MASK='s/[0-9]{12}/<ACCOUNT_ID>/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}/<EMAIL>/g; s/[a-z0-9]{10}\.execute-api/<API_ID>.execute-api/g; s/d[a-z0-9]{12,14}\.cloudfront\.net/<CF_DOMAIN>.cloudfront.net/g; s/us-east-1_[A-Za-z0-9]+/us-east-1_<POOL_ID>/g'
mask() { sed -E "$MASK"; }
# plan を保存し，伏せ字にした表示を results/<名前>.txt に書く
plan_to() { (cd "$TF" && terraform plan -input=false -out=day7.tfplan -no-color > /dev/null && terraform show -no-color day7.tfplan | mask > "$R/$1.txt"); grep -E '^Plan:|No changes' "$R/$1.txt"; grep -E '^  # ' "$R/$1.txt" || true; }
# API Gateway を通さずに Lambda を直接呼ぶ（認証は IAM．画面と同じ形の body を渡す）
ask_lambda() {  # ask_lambda <名前> <質問>
  body=$(python3 -c 'import json,sys; print(json.dumps({"body": json.dumps({"message": sys.argv[1], "conversationHistory": []}, ensure_ascii=False)}, ensure_ascii=False))' "$2")
  (cd "$TF" && aws lambda invoke --function-name "$(terraform output -raw chat_lambda_function_name)" ${QUALIFIER:+--qualifier "$QUALIFIER"} \
     --cli-binary-format raw-in-base64-out --payload "$body" /tmp/lec07_resp.json > /dev/null)
  python3 -c 'import json; r=json.load(open("/tmp/lec07_resp.json")); b=json.loads(r.get("body") or "{}"); print("status", r.get("statusCode")); print(b.get("response") or b)' | mask | tee "$R/$1.txt"
}
logs_to() {  # logs_to <名前> <期間>
  (cd "$TF" && aws logs tail "/aws/lambda/$(terraform output -raw chat_lambda_function_name)" --since "${2:-10m}" \
     --filter-pattern '?"Using model" ?"Bedrock response" ?"Gemini response" ?REPORT ?Switching ?Error') | mask > "$R/$1.txt"; tail -n 6 "$R/$1.txt" | cut -c1-200
}
save() { (cd "$ROOT" && git add lectures/07/results && git commit -q -m "第7回: $1" && git push -q && echo "pushed: $1"); }
# terraform.tfvars の 1 行を書き換える（なければ足す）．値は HCL の書き方のまま渡す
set_tfvar() { f="$TF/terraform.tfvars"; if grep -qE "^$1 *=" "$f"; then sed -i -E "s|^$1 *=.*|$1 = $2|" "$f"; else echo "$1 = $2" >> "$f"; fi; }
del_tfvar() { sed -i -E "/^$1 *=/d" "$TF/terraform.tfvars"; }
expect_plan() { grep -q "^$2" "$R/$1.txt" || { echo "想定外の plan（$1）のため止めます"; grep -E '^Plan|^  # ' "$R/$1.txt"; exit 1; }; }
apply_saved() { (cd "$TF" && terraform apply -input=false -no-color day7.tfplan | grep -E '^Apply complete' | tee "$R/$1.txt"); }
# エイリアス live を n 回呼び，実際に動いたバージョンを数える
call_live() {  # call_live <名前> <回数> [質問]
  fn=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  body=$(python3 -c 'import json,sys; print(json.dumps({"body": json.dumps({"message": sys.argv[1], "conversationHistory": []}, ensure_ascii=False)}, ensure_ascii=False))' "${3:-Hello}")
  for i in $(seq 1 "$2"); do
    aws lambda invoke --function-name "$fn:live" --cli-binary-format raw-in-base64-out --payload "$body" \
      --query ExecutedVersion --output text /tmp/lec07_live.json
  done | sort | uniq -c | tee "$R/$1.txt"
}
# ログをバージョンごとに集計する（回数・エラー・コールドスタートを除いた平均の実行時間・stopReason・モデル）
summarize_logs() {  # summarize_logs <名前> <期間>
  fn=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  aws logs tail "/aws/lambda/$fn" --since "$2" --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT ?Error' | mask > "$R/$1_raw.txt"
  python3 - "$R/$1_raw.txt" <<'PY' | tee "$R/$1.txt"
import re, sys, json, collections
st = collections.defaultdict(lambda: {"calls": 0, "errors": 0, "warm": [], "cold": 0, "stop": collections.Counter(), "model": set(), "out": []})
for line in open(sys.argv[1], encoding="utf-8"):
    m = re.search(r"\[(\d+|\$LATEST)\]", line)
    if not m: continue
    v = st[m.group(1)]
    if "Using model:" in line: v["model"].add(line.rsplit("Using model:", 1)[1].strip())
    elif "Bedrock response:" in line:
        r = json.loads(line.split("Bedrock response:", 1)[1]); v["stop"][r.get("stopReason")] += 1; v["out"].append(r["usage"]["outputTokens"])
    elif "Error:" in line: v["errors"] += 1
    elif "REPORT" in line:
        v["calls"] += 1; d = float(re.search(r"Duration: ([\d.]+) ms", line).group(1))
        if "Init Duration" in line: v["cold"] += 1
        else: v["warm"].append(d)
print("| バージョン | モデル | 回数 | エラー | コールドスタート | 平均の実行時間（ms，コールドスタートを除く） | 出力トークン（平均） | stopReason |")
print("|---|---|---|---|---|---|---|---|")
for k in sorted(st):
    v = st[k]; w = sum(v["warm"]) / len(v["warm"]) if v["warm"] else float("nan"); o = sum(v["out"]) / len(v["out"]) if v["out"] else float("nan")
    print(f"| {k} | {', '.join(sorted(v['model']))} | {v['calls']} | {v['errors']} | {v['cold']} | {w:.0f} | {o:.1f} | {dict(v['stop'])} |")
PY
}
