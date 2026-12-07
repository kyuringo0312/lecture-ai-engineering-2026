#!/usr/bin/env bash
# 第7回 演習 STEP 2〜3: state の保存先・画面のビルド・tfvars・plan（apply はしない）
#   ALLOWED_EMAIL=<自分のアドレス> bash lectures/07/step2_3_plan.sh
set -eu
: "${ALLOWED_EMAIL:?ALLOWED_EMAIL を指定してください}"
source "$(dirname "$0")/lec07_common.sh"
cd "$ROOT"
ACC=$(aws sts get-caller-identity --query Account --output text)
./simplechat/scripts/setup-state-bucket.sh 2>&1 | mask > "$R/step2_state_bucket.txt"
(cd simplechat/frontend && npm ci --no-audit --no-fund > /dev/null && npm run build) 2>&1 | tail -n 4 | mask > "$R/step2_build.txt"
cd "$TF"
[ -f terraform.tfvars ] || cp terraform.tfvars.example terraform.tfvars
sed -i -E "s|^# *allowed_account_ids *=.*|allowed_account_ids = [\"$ACC\"]|; s|you@example.com|$ALLOWED_EMAIL|" terraform.tfvars
grep -E '^(allowed_account_ids|allowed_emails|model_id)' terraform.tfvars | mask
terraform init -input=false -backend-config=backend.hcl -no-color 2>&1 | tail -n 2 | mask > "$R/step3_init.txt"
{ terraform fmt -check && echo "fmt: OK"; terraform validate -no-color; } 2>&1 | mask > "$R/step3_check.txt"
cat "$R/step3_check.txt"
plan_to step3_plan
grep -A3 'aws_iam_role_policy.chat_lambda_bedrock will' "$R/step3_plan.txt" > /dev/null && echo "iam policy found"
save "STEP 2〜3 の結果（plan）"; echo STEP3_DONE
