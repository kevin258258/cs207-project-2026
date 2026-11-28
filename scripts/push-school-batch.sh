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
if [[ $# != 1 || ! $1 =~ ^[1-7]$ ]]; then
  echo '用法：bash scripts/push-school-batch.sh 轮次（1 到 7）' >&2
  exit 2
fi
round=$1
end=${ends[round-1]}
cd "$(dirname "$0")/.."
if ! git cat-file -e "$end^{commit}" 2>/dev/null; then
  git fetch --no-tags origin refs/heads/school/source
  git cat-file -e "$end^{commit}"
fi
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
git push --no-follow-tags "$school" "$end:$ref"
verified=$(school_tip)
if [[ $verified != "$end" ]]; then
  echo "推送后读到的学校分支为 ${verified:-空}，请核对远端进度。" >&2
  exit 1
fi
echo "第 $round 轮已推到学校 GitLab。module-import 终点：$verified"
