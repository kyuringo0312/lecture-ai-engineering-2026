#!/usr/bin/env bash
# 第7回 片付け：アプリのリソース・state 用のバケット・Gemini のシークレットを削除し，残りがないことを確かめる
set -eu
source "$(dirname "$0")/lec07_common.sh"
cd "$ROOT"; git restore simplechat/lambda/index.py   # 発展2-2 の maxTokens = 16 を戻す（Git の版に合わせる）
cd "$TF"
terraform plan -destroy -input=false -no-color -out=destroy.tfplan > /dev/null
terraform show -no-color destroy.tfplan | mask > "$R/cleanup_destroy_plan.txt"
grep -E '^Plan' "$R/cleanup_destroy_plan.txt"
grep -q '^Plan: 0 to add, 0 to change, 37 to destroy.' "$R/cleanup_destroy_plan.txt" || { echo "想定外の削除計画のため止めます"; exit 1; }
terraform apply -input=false -no-color destroy.tfplan | grep -E '^(Destroy|Apply) complete' | tee "$R/cleanup_destroy.txt"
cd "$ROOT"
ACC=$(aws sts get-caller-identity --query Account --output text)
echo "simplechat-tfstate-$ACC-us-east-1" | ./simplechat/scripts/delete-state-bucket.sh 2>&1 | tail -n 4 | mask | tee "$R/cleanup_state_bucket.txt"
aws secretsmanager delete-secret --secret-id simplechat/gemini-api-key --force-delete-without-recovery --query Name --output text | tee "$R/cleanup_secret.txt"
{
  echo "Lambda: $(aws lambda list-functions --query "length(Functions[?starts_with(FunctionName,'simplechat')])")"
  echo "API Gateway: $(aws apigateway get-rest-apis --query "length(items[?starts_with(name,'simplechat')])")"
  echo "Cognito: $(aws cognito-idp list-user-pools --max-results 60 --query "length(UserPools[?starts_with(Name,'simplechat')])")"
  echo "CloudFront: $(aws cloudfront list-distributions --query 'length(DistributionList.Items || `[]`)')"
  echo "S3: $(aws s3api list-buckets --query "length(Buckets[?starts_with(Name,'simplechat')])")"
  echo "CloudWatch Logs: $(aws logs describe-log-groups --log-group-name-prefix /aws/lambda/simplechat --query 'length(logGroups)')"
  echo "Secrets Manager: $(aws secretsmanager list-secrets --query "length(SecretList[?starts_with(Name,'simplechat')])")"
} | tee "$R/cleanup_remaining.txt"
save "片付けの結果"; echo CLEANUP_DONE
