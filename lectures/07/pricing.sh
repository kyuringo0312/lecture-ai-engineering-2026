#!/usr/bin/env bash
# 第7回 宿題（基礎）の月額試算用：AWS Price List API で Nova Lite の単価を調べる
set -u
source "$(dirname "$0")/lec07_common.sh"
aws pricing get-products --region us-east-1 --service-code AmazonBedrock \
  --filters Type=TERM_MATCH,Field=regionCode,Value=us-east-1 --max-items 400 --output json 2>&1 \
| python3 -c '
import json,sys
raw=sys.stdin.read()
try: d=json.loads(raw)
except Exception: print("取得できませんでした:", raw[:300]); sys.exit()
for p in d.get("PriceList", []):
    j=json.loads(p); a=j["product"]["attributes"]
    name=" ".join(str(a.get(k,"")) for k in ("model","usagetype","inferenceType","feature"))
    if "Nova" not in name and "nova" not in name.lower(): continue
    if "Lite" not in name and "lite" not in name.lower(): continue
    for t in j["terms"].get("OnDemand",{}).values():
        for pd in t["priceDimensions"].values():
            print(a.get("usagetype"), "|", pd.get("description"), "|", pd["pricePerUnit"].get("USD"), "/", pd.get("unit"))
' | sort -u | head -20 | tee "$R/basic_pricing.txt"
save "宿題（基礎）の単価"; echo PRICING_DONE
