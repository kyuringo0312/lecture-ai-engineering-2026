#!/usr/bin/env bash
# 第7回 宿題（発展2-2）承認①の前まで：実行先の確認・Green の変更・plan（適用はしない）
set -eu
source "$(dirname "$0")/lec07_common.sh"
ACC=$(aws sts get-caller-identity --query Account --output text)
grep -q "allowed_account_ids = \[\"$ACC\"\]" "$TF/terraform.tfvars" && echo "実行先のアカウント: terraform.tfvars の allowed_account_ids と一致" | tee "$R/adv2_2_step1_account.txt"
sed -i 's/"maxTokens": 512,/"maxTokens": 16,/' "$ROOT/simplechat/lambda/index.py"
(cd "$ROOT" && git diff -U1 simplechat/lambda/index.py) | tee "$R/adv2_2_green.diff"
set_tfvar model_id '"us.amazon.nova-lite-v1:0"'; set_tfvar stable_version '"1"'; set_tfvar canary_weight 0.1
grep -E '^(model_id|stable_version|canary_weight)' "$TF/terraform.tfvars" | tee "$R/adv2_2_step1_tfvars.txt"
plan_to adv2_2_step1_plan
grep -E '~ (function_version|"MODEL_ID"|source_code_hash)|additional_version_weights' "$R/adv2_2_step1_plan.txt" | head
save "宿題（発展2-2）承認①の前の plan"; echo STEP1_READY
