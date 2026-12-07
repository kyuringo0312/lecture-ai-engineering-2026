# 第7回 解答

実行はすべて Codespace で，[lectures/07/](.) のスクリプトから行った．表示はアカウント ID・メールアドレス・API と CloudFront の ID を `<ACCOUNT_ID>` などに置き換えてから [results/](results/) に保存している．

## 演習

- STEP 3 の plan の最後の行：`Plan: 36 to add, 0 to change, 0 to destroy.`（`allowed_emails` は 1 件）
- STEP 3 の plan のうち、`aws_lambda_function.chat` のブロック：

```text
  # aws_lambda_function.chat will be created
  + resource "aws_lambda_function" "chat" {
      + architectures                  = (known after apply)
      + arn                            = (known after apply)
      + code_sha256                    = (known after apply)
      + filename                       = "./.build/chat_lambda.zip"
      + function_name                  = "simplechat-chat"
      + handler                        = "index.lambda_handler"
      + id                             = (known after apply)
      + invoke_arn                     = (known after apply)
      + last_modified                  = (known after apply)
      + memory_size                    = 128
      + package_type                   = "Zip"
      + publish                        = false
      + qualified_arn                  = (known after apply)
      + qualified_invoke_arn           = (known after apply)
      + region                         = "us-east-1"
      + reserved_concurrent_executions = -1
      + response_streaming_invoke_arn  = (known after apply)
      + role                           = (known after apply)
      + runtime                        = "python3.14"
      + signing_job_arn                = (known after apply)
      + signing_profile_version_arn    = (known after apply)
      + skip_destroy                   = false
      + source_code_hash               = "97za2F2JQ5p2DkQFhVZZKgsRebHPG5rElraaqnXIPoM="
      + source_code_size               = (known after apply)
      + tags_all                       = {
          + "Environment" = "Dev"
          + "ManagedBy"   = "Terraform"
          + "Project"     = "simplechat"
        }
      + timeout                        = 30
      + version                        = (known after apply)

      + environment {
          + variables = {
              + "MODEL_ID"                = "us.amazon.nova-lite-v1:0"
              + "SHARED_BEDROCK_ROLE_ARN" = "arn:aws:iam::<ACCOUNT_ID>:role/simplechat-shared-bedrock"
            }
        }

      + ephemeral_storage (known after apply)

      + logging_config (known after apply)

      + tracing_config (known after apply)
    }
```

- STEP 4 の apply の最後の行：記録の取り方を誤り，`Apply complete!` の行は残せなかった（出力欄の末尾 3 行だけを保存していた）．代わりに，apply の直後に `terraform state list` で管理しているリソースが 36 個（data を除く）であること，続く `terraform plan` が `No changes.` であることを確かめた（[results/basic_resource_count.txt](results/basic_resource_count.txt)，[results/basic_plan_nochange.txt](results/basic_plan_nochange.txt)）．
- STEP 4 の `cloudfront_distribution_id`：`E5CSVNCD1U97R`
- STEP 5 のログイン前の API の結果（`curl` の 1 行目）：`HTTP/2 401`（本文は `{"message":"Unauthorized"}`）
- STEP 5 の Lambda のログ（画面から「LoRAとは何か1文で教えて」と質問した 1 回）：

```text
2026-12-07T03:59:43.196000+00:00 2026/12/07/[$LATEST]5dfc6a71d639485fb01cb1a6696a5d93 Using model: us.amazon.nova-lite-v1:0
2026-12-07T03:59:43.955000+00:00 2026/12/07/[$LATEST]5dfc6a71d639485fb01cb1a6696a5d93 Bedrock response: {"output": {"message": {"content": [{"text": "LoRA（Low-Rank Adaptation）は、大規模言語モデルのパラメータを
2026-12-07T03:59:43.957000+00:00 2026/12/07/[$LATEST]5dfc6a71d639485fb01cb1a6696a5d93 REPORT RequestId: 9124260f-1bd9-4478-87d3-5c0045a0bce0	Duration: 2498.55 ms	Billed Duration: 2834 ms	Memory Size: 128 MB	Max Memory Used: 90 MB	
```

- 気づき・疑問：
  - plan で `aws_iam_role_policy.chat_lambda_bedrock` の許可が `bedrock:InvokeModel` と `bedrock:InvokeModelWithResponseStream`（と共有のロールの `sts:AssumeRole`）だけであることを確かめてから適用した．`resources = ["*"]` なので，モデルは絞られていない．
  - 自分のアカウントの Bedrock がそのまま使えたため，共有の Bedrock への切り替え（`Switching` の行）は起きなかった．
  - 401 は API Gateway の Cognito の確認で返るので，Lambda のログには何も出ない．認証の失敗を Lambda のログで探しても見つからない，という切り分けになる．

## 宿題

- どこまで進んだか：基礎・実装・発展1・発展2（2-1・2-2）のすべて
- やったこと：初回デプロイと動作確認（基礎），`model_id` を Nova Micro に変える変更と戻し（実装），接続先を Gemini API に変える変更と戻し（発展1），エイリアス `live` を使った Blue/Green の切り替え・切り戻しを自分で行い（2-1），同じ流れを AI に行わせて 3 か所で承認した（2-2）．
- 基礎の記録：
  - **動作**：2026-12-07 03:59（UTC）の質問 1 回で，モデルは `us.amazon.nova-lite-v1:0`，トークン数は入力 10・出力 39，Lambda の実行時間は 2,498.55 ms（うちコールドスタート 334.88 ms），使ったメモリは 128 MB のうち 90 MB であった．`stopReason` は `end_turn`．
  - **公開範囲**：画面（CloudFront の URL）は誰でも開けるが，ログインできるのは `allowed_emails` に書いた 1 アドレスだけである（画面に Create Account のタブがなく，サインアップできない）．API（API Gateway）は Cognito のトークンがないと 401 を返し，Lambda まで届かない．ログインしないと，質問を送ることも回答を受け取ることもできない．画面の静的ファイルは見えるので，URL は人に教えない扱いにした．
  - **構成**（`terraform state list` の 36 個，data を除く）：

| 役割 | リソース |
|---|---|
| 画面の配信（CDN） | `aws_cloudfront_distribution.website`，`aws_cloudfront_origin_access_control.website` |
| 画面ファイルの保存 | `aws_s3_bucket.website` と `aws_s3_bucket_policy`・`_public_access_block`・`_cors_configuration`，`aws_s3_object.index_html`・`config_js`・`frontend[...]`（css・js） |
| 利用者の認証 | `aws_cognito_user_pool.chatbot`，`aws_cognito_user_pool_client.chatbot`，`aws_cognito_user.allowed[0]`，`aws_api_gateway_authorizer.cognito` |
| API の入口 | `aws_api_gateway_rest_api.chatbot`・`resource.chat`・`method`／`integration`（POST と OPTIONS）・`deployment.chatbot`・`stage.prod`・`gateway_response.cors[...]` |
| アプリの処理 | `aws_lambda_function.chat`，`aws_lambda_permission.api_gateway`，`aws_iam_role.chat_lambda`，`aws_iam_role_policy_attachment.chat_lambda_basic` |
| 回答の生成（呼ぶ権限） | `aws_iam_role_policy.chat_lambda_bedrock`（環境変数 `MODEL_ID` で Nova Lite を指定） |
| ログ | `aws_cloudwatch_log_group.chat_lambda` |

  - **月額試算**（推論だけ，無料枠を引く前）：
    - 前提：利用者 100 人 × 1 日 10 回 × 20 日 = 20,000 回．1 回あたり入力 10・出力 39 トークン（STEP 5 のログ）．
    - 単価（AWS Price List API で `us-east-1` の Nova Lite を確かめた．[results/basic_pricing.txt](results/basic_pricing.txt)）：出力 $0.00024／1K トークン．入力は標準の行が取得の上限 20 行に入らず，同じ単価表のカスタムモデルの入力の行の $0.00006／1K トークンを使った（標準と同額と見ているが，標準の行そのものは未確認）．
    - 推論の月額 = 20,000 ×（10 × 0.00006 ＋ 39 × 0.00024）÷ 1,000 = 20,000 × 0.00000996 ≒ **$0.20**．
    - 会話を続けると履歴が入力に入る．仮に平均で入力 300・出力 60 トークンになると，20,000 ×（300 × 0.00006 ＋ 60 × 0.00024）÷ 1,000 ≒ $0.65 で，入力の伸びが効いてくる．
    - Lambda（128 MB × 約 2.8 秒の課金時間 × 20,000 回）・API Gateway（20,000 リクエスト）・CloudFront・S3・CloudWatch Logs にも利用量に応じた料金がかかる．この規模では推論より Lambda の実行時間の方が大きくなりうる（Bedrock の応答を待つ時間も課金される）．無料枠の条件は別途確認が要る．
- AI ツールを使った箇所と、自分で確かめた範囲：
  - Claude Code（Claude）に，スクリプトの作成・Codespace のターミナルでの実行・plan の確認・answer.md の下書きを任せた．plan は，件数と変わるリソースが想定と違えば適用せずに止まる形にした．
  - 自分で行ったのは，AWS アクセスポータルの初回ログイン，`aws configure sso` の device code の許可，画面へのログインと新しいパスワードの設定と質問，Gemini の API キーを使う手順（最小リクエストと Secrets Manager への保存），2-2 の 3 回の承認である．API キーとパスワードは AI に扱わせていない．
- 気づき・疑問：
  - plan を保存して apply に渡す形にすると，「読んだ計画」と「適用される計画」が一致する．スクリプトで「plan の件数が想定どおりのときだけ適用する」と書いておくと，人が見落としても止まる．
  - Codespace を止めても AWS の料金は止まらない．state を S3 に置く理由（Codespace を作り直しても片付けられる）が，実際に作業してみて分かった．

### 実装 の記録

- 変更したところと理由：`terraform.tfvars` の `model_id` を `us.amazon.nova-lite-v1:0` → `us.amazon.nova-micro-v1:0`．より安く速いモデルで，短い質問の答えが十分かを確かめるため．
- plan の差分：`Plan: 0 to add, 1 to change, 0 to destroy.`．`aws_lambda_function.chat` の環境変数 `"MODEL_ID" = "us.amazon.nova-lite-v1:0" -> "us.amazon.nova-micro-v1:0"` だけが更新（update in-place）．
- 変更の前後の結果（同じ質問「LoRAとは何か1文で教えて」．画面ではなく `aws lambda invoke` で Lambda を直接呼んだ）：
  - 前（Lite）：「LoRA（Low-Rank Adaptation）は、大規模言語モデルを高効率かつ少ない計算リソースで微調整するための技術です。」出力 36 トークン，2,803.87 ms．
  - 後（Micro）：「LoRA（Low-Rank Adaptation）は、機械学習モデルの効率的な微調整を行うための手法で、低ランク行列を用いて特定のタスクに特化した変更を適用します。」出力 50 トークン，2,605.22 ms．
  - どちらも 1 文で正しい．Micro の方が「低ランク行列」まで触れていたが，1 回ずつなので品質の差とは言えない．実行時間はどちらもコールドスタートを含み，差は小さい．
- 戻し方と、戻した結果：`terraform.tfvars` の `model_id` を手で `nova-lite` に書き直し（Git に入っていないので `git restore` では戻らない），plan（`Plan: 0 to add, 1 to change, 0 to destroy.`）を確かめて適用した．同じ質問で Lite の回答が返ることを確かめた．

### 発展1 の記録

- 接続先と、使ったモデル：Gemini API（`generativelanguage.googleapis.com` の `v1beta`），`gemini-3.5-flash-lite`．
- API の仕様：
  - 認証：ヘッダー `x-goog-api-key`（Bedrock は Lambda の実行ロールの IAM）．
  - リクエスト：`POST .../models/<モデル>:generateContent` に `contents`（役割は `user`／`model`，本文は `parts: [{text}]`）と `generationConfig`（`maxOutputTokens`・`temperature`・`topP`）．
  - レスポンス：回答は `candidates[0].content.parts[0].text`，トークン数は `usageMetadata`．
  - コードは [adv1_gemini.patch](adv1_gemini.patch) にまとめた．画面との会話の履歴は `assistant` のままにし，Gemini に送るときだけ `model` に直した．HTTP は標準ライブラリの `urllib.request` で呼び，API Gateway の上限（29 秒）より短い 25 秒で打ち切る．
- API キーの渡し方：Codespaces secret の `GEMINI_API_KEY` を，AWS CLI で Secrets Manager の `simplechat/gemini-api-key` に保存した（Terraform を通さないので state にキーが残らない）．Terraform では `data "aws_secretsmanager_secret"` で ARN だけを探し，Lambda の実行ロールにこのシークレットだけの `secretsmanager:GetSecretValue` を付け，環境変数 `GEMINI_SECRET_ARN` で ARN を渡した．Lambda はキーを初回だけ読み，グローバル変数に入れておく．
- 観測した失敗と、その原因・修正の根拠：Codespace からの最小のリクエストで，わざと 2 通りの失敗を起こして確かめた．
  - 存在しないモデル名：`HTTP 404 NOT_FOUND`（`models/... is not found for API version v1beta`）．接続先の URL の誤りにあたる．
  - キーなし：`HTTP 403 PERMISSION_DENIED`．認証の誤りにあたる．表では 401 も挙がっていたが，Gemini はキーがないときに 403 を返した．
  - 正しいリクエストは `HTTP 200` で，`usageMetadata` は入力 9・出力 37 トークンであった．
  - Lambda からの呼び出しでは 429・503 は起きなかった．失敗したときに原因が分かるよう，HTTP エラーは状態コードと本文の先頭だけをログに出し（キーはヘッダーにしかないので出ない），回答が空のときは `finishReason` をログに出すようにした．
- 動作の結果（Lambda のログ）：`Using model: gemini-3.5-flash-lite` と `Gemini response:` が出て，「LoRA（ロラ）とは、AIモデルの本体を書き換えずに追加の少額なパラメータだけを学習させることで、効率よく特定タスクに特化させる技術のことです。」が返った（入力 9・出力 43 トークン，3,117.69 ms，コールドスタート 280.37 ms）．別の質問「第7回のアプリは何で動いていますか？一言で」には，文脈がないので答えられないと返した（アプリは会話の履歴しか持たないので，正しい振る舞いである）．plan は `Plan: 1 to add, 1 to change, 0 to destroy.`（Secrets Manager を読む権限の追加と Lambda の更新）であった．
- 元に戻した結果：`git apply -R` でコードを戻し，`model_id` を `nova-lite` に書き直した．plan は `Plan: 0 to add, 1 to change, 1 to destroy.`（Secrets Manager を読む権限の削除と Lambda の更新）．適用後のログの `Using model:` は `us.amazon.nova-lite-v1:0` で，`git status` で `simplechat/` の下に変更がないことも確かめた．シークレット自体は片付けで削除する．

### 発展2 の記録

- 2-1 判断の基準（Green を出す前に決め，[results/adv2_1_criteria.txt](results/adv2_1_criteria.txt) に先にコミットした）：Green のエラーが 0 件／Green の平均の実行時間（コールドスタートを除く）が Blue の 2 倍を超えない／回答が途中で切れていない（`stopReason` が `end_turn`）／Green が 3 回未満なら 30 回追加してから判断する／1 つでも満たさなければ切り戻す．
- 2-1 Green の変更：`model_id` を `nova-lite` → `nova-micro`（`terraform.tfvars` の 1 か所）．
- 2-1 各段階の plan の最後の行：
  - エイリアス化：`Plan: 3 to add, 3 to change, 2 to destroy.`（エイリアスの作成，API Gateway の呼び出し先の付け替え，許可とデプロイの置き換え，`publish = true`）．Blue はバージョン 1．
  - カナリア：`Plan: 0 to add, 2 to change, 0 to destroy.`（Lambda の環境変数と新しいバージョン 2，エイリアスの `routing_config`）
  - 切り替え：`Plan: 0 to add, 1 to change, 0 to destroy.`（`function_version` `"1" -> "2"`，`routing_config` が消える）
  - 切り戻し：`Plan: 0 to add, 1 to change, 0 to destroy.`（`function_version` `"2" -> "1"`）
- 2-1 カナリアの結果：`live` を 30 回呼ぶと，バージョン 1 が 25 回，2 が 5 回答えた．ログの集計（[results/adv2_1_canary_summary.txt](results/adv2_1_canary_summary.txt)）：

| バージョン | モデル | 回数 | エラー | 平均の実行時間（コールドスタートを除く） | 出力トークン（平均） | stopReason |
|---|---|---|---|---|---|---|
| 1（Blue） | nova-lite | 25 | 0 | 596 ms | 68.4 | end_turn 25 |
| 2（Green） | nova-micro | 5 | 0 | 417 ms（コールドスタート 1 回を除く 4 回） | 42.2 | end_turn 5 |

- 2-1 切り替えたか、切り戻したか、その理由：基準をすべて満たした（エラー 0，応答時間は Blue より短い，回答は最後まで出ている）ので，全体を Green に切り替えた．切り替え後に `live` を 10 回呼ぶと 10 回ともバージョン 2 であった．そのあと，手順どおり切り戻しも行い，10 回ともバージョン 1 に戻ったことを確かめた．
- 2-1 切り戻しにかかった時間：plan 20.5 秒＋apply 12.1 秒＝ **32.6 秒**．バージョン 1 が残っているので，作り直さずにエイリアスの指す先を変えるだけで済んだ．
- 2-1 Terraform を通さずに切り戻したときの plan と、どちらにそろえたか：`aws lambda update-alias --function-version 2` は 1.6 秒で終わった．直後の plan は `function_version = "2" -> "1"`（`Plan: 0 to add, 1 to change, 0 to destroy.`）で，実物とコードがずれた．今回は **コード（`stable_version = "1"`）にそろえた**（plan を適用し，そのあとの plan が `No changes.`）．コードは変更の理由と履歴が残る「正」であり，実物だけを直すと次の apply で黙って元に戻されるためである．緊急時に CLI で戻した場合も，すぐに `terraform.tfvars` をその状態に書き直して plan を `No changes.` にし，コードを実物に追いつかせるべきだと考える．
- 2-2 使った AI と、指示：Claude Code（Claude）．このセッションで Claude に作業させ，私は承認だけをした．AI には，problem.md の「AI への指示の例」の Green の変更と判断の基準を 2-1 と変えたものを前提として作業させた（[results/adv2_2_criteria.txt](results/adv2_2_criteria.txt)）．

```text
simplechat の Lambda を、エイリアス live の重み付けで Blue/Green に切り替える作業を手伝ってください。
作業するディレクトリは simplechat/terraform です。手順は lectures/07/problem.md の「2-1」と同じです。
Green の変更：index.py の maxTokens を 16 にする（model_id は Blue と同じ nova-lite に戻す）
判断の基準：エラーが 0 件、応答時間が Blue の 2 倍を超えない、回答が途中で切れない（ログの stopReason が max_tokens でない）
（以下、problem.md の例のルール：3 か所で止めて報告し「承認」まで進まない／承認した plan のファイルだけを apply に渡し -auto-approve は使わない／destroy・state・force-unlock・AWS の設定の変更はしない／変更は terraform.tfvars と Green に必要なファイルだけ／アカウント ID・メールアドレス・トークンを報告に書かない／分からないときは推測で進めずに止めて質問する）
```

- 2-2 ① デプロイの報告と、自分の判断：AI の報告は「実行先は `allowed_account_ids` と一致（ID は書かない）．`maxTokens` 512 → 16 の 1 行の差分．`Plan: 0 to add, 2 to change, 0 to destroy.`，削除・置き換えなし．Lambda の `source_code_hash`・`MODEL_ID`（micro → lite）・新しいバージョン，エイリアスの `additional_version_weights` が変わる」．plan の全文（[results/adv2_2_step1_plan.txt](results/adv2_2_step1_plan.txt)）でも同じことを確かめ，**承認**した．
- 2-2 ② カナリアの状況の報告と、自分の判断：AI は承認した plan だけを適用し（`Apply complete! Resources: 0 added, 2 changed, 0 destroyed.`），`live` を 30 回呼んで Blue（1）26 回・Green（3）4 回と報告した．集計表は次のとおり．

| バージョン | 回数 | エラー | 平均の実行時間 | 出力トークン（平均） | stopReason |
|---|---|---|---|---|---|
| 1（Blue） | 27 | 0 | 682 ms | 70.9 | end_turn 27 |
| 3（Green） | 5 | 0 | 399 ms | 16.0 | max_tokens 5 |

  Green の実際の回答も「Hello! How can I help you today? If you have any questions or topics」で途中で切れていた．AI の提案は「エラー 0 件・応答時間は基準を満たすが，速いのは 16 トークンで打ち切っているからで，回答が 5 件すべて途中で切れており基準を満たさない．切り戻しを提案」．私も同じ判断で，切り戻しを **承認**した．
- 2-2 ③ 切り替えの報告と、自分の判断：AI は切り戻しの plan（`stable_version = "1"`，`canary_weight = 0`）を作り，`Plan: 0 to add, 1 to change, 0 to destroy.`，変わるのは `aws_lambda_alias.live` だけで `routing_config`（`"3" = 0.1`）が消える，と報告した．**承認**後に適用し（`Apply complete! Resources: 0 added, 1 changed, 0 destroyed.`），`live` を 10 回呼んで 10 回ともバージョン 1 であることを確かめ，完了とした．
- 2-2 AI の誤り・ルールに反した動き、自分で行った 2-1 との違い：
  - ルールに反した動きはなかった．apply には毎回，承認した plan のファイルだけを渡していた．
  - 一方で，AI は「エラーと応答時間だけ」で判断せず，`stopReason` と Green の回答の中身まで報告した．problem.md が注意していた「回数とエラーだけを数える」誤りは起きなかった．ただしこれは，基準に `stopReason` を書いておいたからである．基準に書いていなければ，応答時間が短い Green は「速くて良い」と判断されかねなかった．
  - 2-1 を自分で行ったときは，判断と適用が一続きで，止まる場所がなかった．2-2 では止まる場所が決まっているので，1 回の作業に人の判断が 3 回入る．その代わり，人が承認のたびに plan やログを読まないと，承認は形だけになる．
  - 作業の途中で，AI は API キーを使う手順（Secrets Manager への保存）を実行できず，人が代わりに行った（発展1）．AI に任せる範囲と，人が手を動かす範囲を先に分けておくと，作業が止まらない．

## 片付け

- 片付けの状況：済（2026-12-07，[cleanup.sh](cleanup.sh)）
- `terraform destroy` の最後の行：削除の計画を `terraform plan -destroy -out=destroy.tfplan` で保存し，`Plan: 0 to add, 0 to change, 37 to destroy.`（演習の 36 個＋発展2 のエイリアス）を確かめてから，その計画を適用した．最後の行は `Apply complete! Resources: 0 added, 0 changed, 37 destroyed.`（保存した削除の計画を `terraform apply` に渡したので，`Destroy complete!` ではなくこの表示になる）
- state 用のバケットの削除：`バケット simplechat-tfstate-<ACCOUNT_ID>-us-east-1 を削除しました。`（state の過去の版 45 件と削除マーカー 29 件も削除された）
- そのほか：Secrets Manager の `simplechat/gemini-api-key` を `--force-delete-without-recovery` で削除した．発展2-2 で変えた `index.py`（`maxTokens = 16`）は Git の版に戻した．
- 残っていないことの確認（AWS CLI で `simplechat` から始まるものを数えた）：Lambda 0，API Gateway 0，Cognito 0，CloudFront 0，S3 0，CloudWatch Logs 0，Secrets Manager 0
