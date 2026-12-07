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
