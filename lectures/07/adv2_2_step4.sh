#!/usr/bin/env bash
# 第7回 宿題（発展2-2）承認③のあと：承認された plan だけを適用し，すべて Blue に戻ったかを確かめる
set -eu
source "$(dirname "$0")/lec07_common.sh"
apply_saved adv2_2_step4_apply
sleep 5; call_live adv2_2_step4_calls 10
save "宿題（発展2-2）切り戻しの結果"; echo STEP4_DONE
