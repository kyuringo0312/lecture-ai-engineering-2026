#!/usr/bin/env bash
# 第7回 宿題（発展2-2）承認①のあと：承認された plan だけを適用し，カナリアの状況を集計する
set -eu
source "$(dirname "$0")/lec07_common.sh"
cd "$TF"
apply_saved adv2_2_step2_apply
V3=$(terraform output -raw chat_lambda_latest_version); echo "Green のバージョン: $V3" | tee "$R/adv2_2_versions.txt"
sleep 10; START=$(date +%s)
call_live adv2_2_canary_calls 30
G=$(awk -v v="$V3" '$2==v{print $1}' "$R/adv2_2_canary_calls.txt"); G=${G:-0}
if [ "$G" -lt 3 ]; then echo "Green が $G 回なので 30 回追加" | tee -a "$R/adv2_2_versions.txt"; call_live adv2_2_canary_calls_more 30; fi
QUALIFIER=$V3 ask_lambda adv2_2_green_answer "Hello"
QUALIFIER=1 ask_lambda adv2_2_blue_answer "Hello"
sleep 15; summarize_logs adv2_2_canary_summary "$(( $(date +%s) - START + 30 ))s"
save "宿題（発展2-2）承認②の前のカナリアの状況"; echo STEP2_READY
