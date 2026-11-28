#!/usr/bin/env bash
set -eu

school='git@mirrors.sustech.edu.cn:cs207fall26/tue78_02/project.git'
ref='refs/heads/module-import'
ends=(
  dade091c74294ed5b48f4d63cf2a47b7d07c910b
  0f65c7ebfa3769e82ed58ce089387cb14daa8bfc
  83ec60d4d2eb5196179e417767418440400e2451
  077b19e69d8052082626c96da721b28400fb4174
  3278a5ec75fb4e337c1f2ec927fee48f58e12331
  f45c064af4b7f467e670a2da0f73bbea6576603e
  40c235655ca93966bd66220fa8075cad6190a289
)
owners=(2 3 1 2 1 3 1)
total=${#ends[@]}

if [[ $# == 1 && $1 =~ ^[1-7]$ ]]; then
  requested_round=$1
  member=''
elif [[ $# == 2 && $1 == --auto && $2 =~ ^[1-3]$ ]]; then
  requested_round=''
  member=$2
else
  echo '用法：bash scripts/push-school-batch.sh --auto 组员编号（1–3），或传一个轮次（1–7）' >&2
  exit 2
fi

cd "$(dirname "$0")/.."
if ! git cat-file -e "${ends[total-1]}^{commit}" 2>/dev/null; then
  git fetch --no-tags origin refs/heads/school/source
  git cat-file -e "${ends[total-1]}^{commit}"
fi

school_round() {
  local line tip i
  line=$(git ls-remote --refs "$school" "$ref") || return 1
  if [[ -z $line ]]; then
    echo 0
    return
  fi
  tip=${line%%[[:space:]]*}
  for ((i=0; i<total; i++)); do
    if [[ $tip == "${ends[i]}" ]]; then
      echo $((i+1))
      return
    fi
  done
  echo "学校分支指向本计划以外的提交 $tip，请核对已有分支。" >&2
  return 1
}

# The target is fixed by the caller's round or their final assigned batch.
last=$requested_round
if [[ -n $member ]]; then
  for ((i=0; i<total; i++)); do
    if [[ ${owners[i]} == "$member" ]]; then last=$((i+1)); fi
  done
fi
waiting_for=''
done_round=$(school_round)
while (( done_round < last )); do
  next=$((done_round+1))
  owner=${owners[done_round]}
  if [[ -n $requested_round && $requested_round != "$next" ]]; then
    echo "学校下一轮是第 $next 轮（$owner 号），你指定的是第 $requested_round 轮。" >&2
    exit 1
  fi
  if [[ -n $member && $member != "$owner" ]]; then
    if [[ $waiting_for != "$next" ]]; then
      echo "等待 $owner 号推送第 $next 轮，每 60 秒自动查看学校进度。"
      waiting_for=$next
    fi
    sleep 60
    done_round=$(school_round)
    continue
  fi
  end=${ends[done_round]}
  git push --no-follow-tags "$school" "$end:$ref"
  done_round=$(school_round)
  if (( done_round < next )); then
    echo "未能从学校分支确认第 $next 轮的提交，请核对远端进度。" >&2
    exit 1
  fi
  echo "已在学校分支确认第 $next 轮提交 $end"
done
echo "本次任务已完成。学校分支 module-import 已到第 $done_round 轮，终点 ${ends[done_round-1]}。"
