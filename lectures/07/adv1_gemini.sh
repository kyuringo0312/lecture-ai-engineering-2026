#!/usr/bin/env bash
# 第7回 宿題（発展1）: LLM の接続先を Gemini API に変え，確かめてから元に戻す
#   bash lectures/07/adv1_gemini.sh
set -eu
source "$(dirname "$0")/lec07_common.sh"
: "${GEMINI_API_KEY:?Codespaces secret の GEMINI_API_KEY がありません}"
GM=gemini-3.5-flash-lite
URL="https://generativelanguage.googleapis.com/v1beta/models"
# 1. 最小の 1 リクエスト（成功・存在しないモデル・キーなし）．キーは表示しない
call() {  # call <名前> <モデル> <キーを付けるか(1/0)>
  hdr=(); [ "$3" = 1 ] && hdr=(-H "x-goog-api-key: $GEMINI_API_KEY")
  curl -s -o /tmp/g.json -w '%{http_code}' "$URL/$2:generateContent" "${hdr[@]}" -H 'Content-Type: application/json' \
    -d '{"contents":[{"role":"user","parts":[{"text":"桃太郎の話を3行で教えて"}]}]}' > /tmp/g.code
  python3 - "$1" <<'PY' | tee -a "$R/adv1_curl.txt"
import json, sys
code = open("/tmp/g.code").read(); r = json.load(open("/tmp/g.json"))
if "candidates" in r:
    print(f"[{sys.argv[1]}] HTTP {code}: {r['candidates'][0]['content']['parts'][0]['text'][:120]!r} usage={r.get('usageMetadata')}")
else:
    e = r.get("error", {}); print(f"[{sys.argv[1]}] HTTP {code}: {e.get('status')} {str(e.get('message'))[:160]}")
PY
}
: > "$R/adv1_curl.txt"
call ok "$GM" 1; call wrong_model gemini-0.0-none 1; call no_key "$GM" 0
# 2. キーを Secrets Manager に保存する（すでにあれば作らない）
aws secretsmanager describe-secret --secret-id simplechat/gemini-api-key > /dev/null 2>&1 \
  || aws secretsmanager create-secret --name simplechat/gemini-api-key --secret-string "$GEMINI_API_KEY" --query Name --output text
# 3. コードを変えて，plan を確かめてから適用する
cd "$ROOT"; git apply lectures/07/adv1_gemini.patch
sed -i -E "s|^model_id *=.*|model_id = \"$GM\"|" "$TF/terraform.tfvars"
plan_to adv1_plan
grep -q '^Plan: 1 to add, 1 to change, 0 to destroy.' "$R/adv1_plan.txt" || { echo "想定外の plan のため止めます"; git apply -R lectures/07/adv1_gemini.patch; exit 1; }
(cd "$TF" && terraform apply -input=false -no-color day7.tfplan | grep -E '^Apply complete' | tee "$R/adv1_apply.txt")
sleep 8
for n in 1 2 3; do ask_lambda adv1_ask "LoRAとは何か1文で教えて" && grep -q 'status 200' "$R/adv1_ask.txt" && break; sleep 20; done
ask_lambda adv1_ask_history_free "第7回のアプリは何で動いていますか？一言で" || true
sleep 5; logs_to adv1_logs 10m
# 4. 元に戻す（Bedrock の nova-lite）
git apply -R lectures/07/adv1_gemini.patch
sed -i -E 's|^model_id *=.*|model_id = "us.amazon.nova-lite-v1:0"|' "$TF/terraform.tfvars"
plan_to adv1_revert_plan
grep -q '^Plan: 0 to add, 1 to change, 1 to destroy.' "$R/adv1_revert_plan.txt" || { echo "想定外の plan のため止めます"; exit 1; }
(cd "$TF" && terraform apply -input=false -no-color day7.tfplan | grep -E '^Apply complete' | tee "$R/adv1_revert_apply.txt")
sleep 8; ask_lambda adv1_reverted "LoRAとは何か1文で教えて"; sleep 5; logs_to adv1_revert_logs 3m
git status --short simplechat | tee "$R/adv1_git_status.txt"
save "宿題（発展1）の結果"; echo ADV1_DONE
