#!/usr/bin/env bash
# 第7回 宿題（発展1）の前半：API キーを使う手順（本人が実行する）
#   bash lectures/07/adv1_key_steps.sh
# 1. Codespaces から Gemini API へ最小の 1 リクエストを送る（成功・存在しないモデル・キーなし）
# 2. キーを AWS Secrets Manager に保存する（Terraform を通さないので state に残らない）
# キーの値は表示もファイルへの記録もしない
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
save "宿題（発展1）の Gemini API の最小リクエスト"; echo KEY_STEPS_DONE
