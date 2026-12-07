#!/usr/bin/env bash
# 第7回 宿題（発展2-1）: エイリアス live で Blue/Green に切り替え，切り戻す
#   bash lectures/07/adv2_1_bluegreen.sh
set -eu
source "$(dirname "$0")/lec07_common.sh"
cd "$TF"
# 1. エイリアスを経由する構成にする
plan_to adv2_1_step1_plan; expect_plan adv2_1_step1_plan 'Plan: 3 to add, 3 to change, 2 to destroy.'
apply_saved adv2_1_step1_apply
V1=$(terraform output -raw chat_lambda_latest_version); echo "Blue のバージョン: $V1" | tee "$R/adv2_1_versions.txt"
sleep 90  # API Gateway から呼ぶ許可の置き換えが反映されるまで待つ
QUALIFIER=live ask_lambda adv2_1_step1_ask "Hello"
# 3. Green（model_id を nova-micro に変える）を作り，10% だけ流す
set_tfvar model_id '"us.amazon.nova-micro-v1:0"'; set_tfvar stable_version "\"$V1\""; set_tfvar canary_weight 0.1
plan_to adv2_1_step3_plan; expect_plan adv2_1_step3_plan 'Plan: 0 to add, 2 to change, 0 to destroy.'
apply_saved adv2_1_step3_apply
V2=$(terraform output -raw chat_lambda_latest_version); echo "Green のバージョン: $V2" | tee -a "$R/adv2_1_versions.txt"
sleep 10; START=$(date +%s)
# 4. カナリアの状況（Green が 3 回未満なら 30 回追加）
call_live adv2_1_canary_calls 30
G=$(awk -v v="$V2" '$2==v{print $1}' "$R/adv2_1_canary_calls.txt"); G=${G:-0}
if [ "$G" -lt 3 ]; then echo "Green が $G 回なので 30 回追加" | tee -a "$R/adv2_1_versions.txt"; call_live adv2_1_canary_calls_more 30; fi
sleep 15; summarize_logs adv2_1_canary_summary "$(( $(date +%s) - START + 30 ))s"
# 5. 全体を Green に切り替える
set_tfvar stable_version "\"$V2\""; set_tfvar canary_weight 0
plan_to adv2_1_step5_plan; expect_plan adv2_1_step5_plan 'Plan: 0 to add, 1 to change, 0 to destroy.'
apply_saved adv2_1_step5_apply
sleep 5; call_live adv2_1_step5_calls 10
# 6. 切り戻す（時間を測る）
set_tfvar stable_version "\"$V1\""
T0=$(date +%s.%N)
plan_to adv2_1_step6_plan; expect_plan adv2_1_step6_plan 'Plan: 0 to add, 1 to change, 0 to destroy.'
T1=$(date +%s.%N); apply_saved adv2_1_step6_apply; T2=$(date +%s.%N)
python3 -c "import sys; a,b,c=map(float,sys.argv[1:]); print(f'切り戻し: plan {b-a:.1f} 秒 + apply {c-b:.1f} 秒 = {c-a:.1f} 秒')" "$T0" "$T1" "$T2" | tee "$R/adv2_1_rollback_time.txt"
sleep 5; call_live adv2_1_step6_calls 10
# 7. Terraform を通さずに切り戻す（CLI）と，実物とコードがずれる
FN=$(terraform output -raw chat_lambda_function_name)
T3=$(date +%s.%N); aws lambda update-alias --function-name "$FN" --name live --function-version "$V2" --query FunctionVersion --output text; T4=$(date +%s.%N)
python3 -c "import sys; a,b=map(float,sys.argv[1:]); print(f'CLI でのエイリアス変更: {b-a:.1f} 秒')" "$T3" "$T4" | tee -a "$R/adv2_1_rollback_time.txt"
plan_to adv2_1_step7_drift_plan
grep -E 'function_version' "$R/adv2_1_step7_drift_plan.txt" | tee "$R/adv2_1_step7_drift.txt"
# コード（stable_version = Blue）に合わせて戻す
expect_plan adv2_1_step7_drift_plan 'Plan: 0 to add, 1 to change, 0 to destroy.'
apply_saved adv2_1_step7_apply
plan_to adv2_1_final_plan
save "宿題（発展2-1）の結果"; echo ADV2_1_DONE
