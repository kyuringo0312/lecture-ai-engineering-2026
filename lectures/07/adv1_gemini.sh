#!/usr/bin/env bash
# 第7回 宿題（発展1）の後半：接続先を Gemini API に変えて確かめ，元に戻す
#   （先に lectures/07/adv1_key_steps.sh でキーを Secrets Manager に保存しておく．ここではキーを使わない）
#   bash lectures/07/adv1_gemini.sh
set -eu
source "$(dirname "$0")/lec07_common.sh"
GM=gemini-3.5-flash-lite
aws secretsmanager describe-secret --secret-id simplechat/gemini-api-key --query Name --output text  # 保存済みか（名前だけ）を確かめる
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
