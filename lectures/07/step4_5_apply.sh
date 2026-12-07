#!/usr/bin/env bash
# 第7回 演習 STEP 4〜5: 保存した plan を適用し，出力と 401 を確かめる
#   bash lectures/07/step4_5_apply.sh
set -eu
source "$(dirname "$0")/lec07_common.sh"
cd "$TF"
terraform apply -input=false -no-color day7.tfplan 2>&1 | tail -n 3 | mask | tee "$R/step4_apply.txt"
terraform output -no-color | grep -E 'cloudfront_distribution_id|chat_lambda_function_name|model_id|aws_region' | tee "$R/step4_output.txt"
curl -s -i -X POST "$(terraform output -raw chat_api_endpoint)" -H 'Content-Type: application/json' \
  -d '{"message":"hello","conversationHistory":[]}' | grep -iE '^HTTP|^\{' | mask | tee "$R/step5_curl.txt"
terraform state list | tee "$R/basic_state_list.txt" | wc -l
save "STEP 4〜5 の結果（apply・401）"; echo STEP4_DONE
