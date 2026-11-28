#!/usr/bin/env bash
set -eu

school='git@mirrors.sustech.edu.cn:cs207fall26/tue78_02/project.git'
ref='refs/heads/module-import'
ends=(
  4f7bcf2f34dd4a71fa8ea13603fab7cbbc6e8198
  a224d730b18f71e8066cbfd11186906f407bd9c3
  1b8fc38179b69da82399e5bc80a6efe31748ab57
  b7f23852827b25e60ac9559525d08d31c5497f9b
  6cd7a70918cdb15d4710951c8c6a981275524c37
  42a52a93698a3a7b745313a1d07f2509eaa5cd3b
  1eb296b164ab0759d2a5beb7eb82e4b5614535c0
)
if [[ $# != 1 || ! $1 =~ ^[1-7]$ ]]; then
  echo '用法：bash scripts/push-school-batch.sh 轮次（1 到 7）' >&2
  exit 2
fi
round=$1
end=${ends[round-1]}
cd "$(dirname "$0")/.."
git cat-file -e "$end^{commit}"
school_tip() {
  local result
  result=$(git ls-remote --refs "$school" "$ref") || return 1
  printf '%s' "${result%%[[:space:]]*}"
}
tip=$(school_tip)
for ((i=round-1; i<${#ends[@]}; i++)); do
  if [[ $tip == "${ends[i]}" ]]; then
    echo "第 $round 轮已包含在学校分支中。当前终点：$tip"
    exit 0
  fi
done
previous=''
if (( round > 1 )); then previous=${ends[round-2]}; fi
if [[ $tip != "$previous" ]]; then
  echo "轮次不匹配。学校分支当前为 ${tip:-空}，本轮需要 ${previous:-空}。请和上一位核对。" >&2
  exit 1
fi
git push "$school" "$end:$ref"
verified=$(school_tip)
if [[ $verified != "$end" ]]; then
  echo "推送后读到的学校分支为 ${verified:-空}，请核对远端进度。" >&2
  exit 1
fi
echo "第 $round 轮已推到学校 GitLab。module-import 终点：$verified"
