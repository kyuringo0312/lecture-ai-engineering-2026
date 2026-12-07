#!/usr/bin/env bash
# 第7回 宿題（発展2-2）承認②のあと：切り戻し（canary_weight = 0，stable_version = 1）の plan を作る（適用はしない）
set -eu
source "$(dirname "$0")/lec07_common.sh"
set_tfvar stable_version '"1"'; set_tfvar canary_weight 0
grep -E '^(model_id|stable_version|canary_weight)' "$TF/terraform.tfvars" | tee "$R/adv2_2_step3_tfvars.txt"
plan_to adv2_2_step3_plan
grep -E 'function_version|routing_config|additional_version_weights' "$R/adv2_2_step3_plan.txt"
save "宿題（発展2-2）承認③の前の切り戻しの plan"; echo STEP3_READY
