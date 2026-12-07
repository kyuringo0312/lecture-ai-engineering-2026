#!/usr/bin/env bash
# 第7回 STEP 5 のログ・宿題（基礎）の記録・宿題（実装）：model_id を nova-micro に変えて比べ，元に戻す
#   bash lectures/07/step5_basic_impl.sh
set -eu
source "$(dirname "$0")/lec07_common.sh"
Q='LoRAとは何か1文で教えて'
logs_to step5_logs 90m
(cd "$TF" && terraform state list | grep -vc '^data\.' | sed 's/^/管理しているリソース数（data を除く）: /' | tee "$R/basic_resource_count.txt")
plan_to basic_plan_nochange
# 実装: 変更前（nova-lite）
ask_lambda impl_before "$Q"; sleep 2
sed -i -E 's|^model_id *=.*|model_id = "us.amazon.nova-micro-v1:0"|' "$TF/terraform.tfvars"
plan_to impl_plan
grep -q '^Plan: 0 to add, 1 to change, 0 to destroy.' "$R/impl_plan.txt" || { echo "想定外の plan のため止めます"; exit 1; }
(cd "$TF" && terraform apply -input=false -no-color day7.tfplan | grep -E '^Apply complete' | tee "$R/impl_apply.txt")
sleep 5; ask_lambda impl_after "$Q"; sleep 5
logs_to impl_logs 10m
# 元に戻す
sed -i -E 's|^model_id *=.*|model_id = "us.amazon.nova-lite-v1:0"|' "$TF/terraform.tfvars"
plan_to impl_revert_plan
grep -q '^Plan: 0 to add, 1 to change, 0 to destroy.' "$R/impl_revert_plan.txt" || { echo "想定外の plan のため止めます"; exit 1; }
(cd "$TF" && terraform apply -input=false -no-color day7.tfplan | grep -E '^Apply complete' | tee "$R/impl_revert_apply.txt")
sleep 5; ask_lambda impl_reverted "$Q"
save "STEP 5 のログと宿題（基礎・実装）の結果"; echo IMPL_DONE
