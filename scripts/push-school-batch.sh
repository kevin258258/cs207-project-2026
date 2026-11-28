#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
school='git@mirrors.sustech.edu.cn:cs207fall26/tue78_02/project.git'
ref='refs/heads/dev'
legacy_ref='refs/heads/submission-authored'
source_tip=40c235655ca93966bd66220fa8075cad6190a289
ends=(4 6 9 11 14 18 20)
owners=(2 3 1 2 1 3 1)

merge=false
if [[ $# == 3 && $1 == --auto && $2 == 1 && $3 == --merge ]]; then
  merge=true
  set -- --auto 1
fi
if [[ $# == 2 && $1 == --auto && $2 =~ ^[1-3]$ ]]; then
  member=$2
  only=0
elif [[ $# == 1 && $1 =~ ^[1-7]$ ]]; then
  only=$1
  member=${owners[only-1]}
else
  echo '用法：bash scripts/push-school-batch.sh --auto 组员编号（1–3），组长可在 --auto 1 后加 --merge，或传一个轮次（1–7）' >&2
  exit 2
fi

if ! git cat-file -e "$source_tip^{commit}" 2>/dev/null; then
  git fetch --no-tags origin refs/heads/school/source
fi
source_history=$(git rev-list --reverse "$source_tip")
sources=()
while IFS= read -r commit; do sources+=("$commit"); done <<< "$source_history"
[[ ${#sources[@]} == 20 ]] || { echo '源码版本不符。' >&2; exit 1; }

name=$(git config --get user.name || true)
email=$(git config --get user.email || true)
if [[ -z $name || -z $email ]]; then
  echo '请在此克隆配置 git config --local user.name 和 user.email，邮箱用本人学校 GitLab 已验证的地址。' >&2
  exit 1
fi
export GIT_AUTHOR_NAME="$name" GIT_COMMITTER_NAME="$name"
export GIT_AUTHOR_EMAIL="$email" GIT_COMMITTER_EMAIL="$email"
unset GIT_AUTHOR_DATE GIT_COMMITTER_DATE

last=0
echo "拟署名：$name <$email>。请核对以下模块是否由你实际编写："
start=0
for i in "${!ends[@]}"; do
  round=$((i+1))
  if [[ ${owners[i]} == "$member" && ( $only == 0 || $only == "$round" ) ]]; then
    last=$round
    for ((j=start; j<ends[i]; j++)); do
      printf '%02d  %s\n' "$((j+1))" "$(git show -s --format=%s "${sources[j]}")"
    done
  fi
  start=${ends[i]}
done
printf '若姓名、已验证邮箱和上述模块作者均正确，请本人输入 YES：'
IFS= read -r answer && [[ $answer == YES ]] || { echo '已退出。'; exit 1; }

if $merge; then
  command -v python3 >/dev/null || { echo '组长自动合并功能需要 Python 3。' >&2; exit 1; }
  api_token=${CS207_GITLAB_TOKEN:-}
  if [[ -z $api_token ]]; then
    printf '输入你在学校 GitLab 的 api 令牌（输入隐藏）：' >&2
    IFS= read -rs api_token
    echo >&2
  fi
  [[ -n $api_token ]] || { echo '未提供学校 GitLab API 令牌。' >&2; exit 1; }
fi

# Fetch the school template. Keep school-only files until a source commit
# supplies a replacement (for example the project README in the last round).
git fetch -q --no-tags "$school" refs/heads/main
school_main=$(git rev-parse FETCH_HEAD)
scratch=$(mktemp -d)
trap 'rm -f "$scratch/index" "$scratch/index.lock"; rmdir "$scratch"' EXIT
base=$school_main
import_tree() (
  local source=$1
  if [[ -z $base ]]; then
    git rev-parse "$source^{tree}"
  else
    export GIT_INDEX_FILE="$scratch/index"
    git read-tree "$base"
    git ls-tree -r -z "$source" | git update-index -z --index-info
    git write-tree
  fi
)

# Validate each imported tree, its recorded source, and its place in the chain.
read_progress() {
  local history hash actual source ordinal=0 round_index=0 who address index parents prior=''
  local member_emails=('' '' '' '')
  local refs active_ref="$ref"
  refs=$(git ls-remote --refs "$school" "$ref" "$legacy_ref")
  parent=$(awk -v ref="$ref" '$2 == ref {print $1}' <<< "$refs")
  if [[ -z $parent ]]; then
    parent=$(awk -v ref="$legacy_ref" '$2 == ref {print $1}' <<< "$refs")
    if [[ -n $parent ]]; then active_ref=$legacy_ref; fi
  fi
  completed=0
  if [[ -z $parent ]]; then
    base=$school_main
    parent=$base
    return 0
  fi
  if ! git cat-file -e "$parent^{commit}" 2>/dev/null; then
    git fetch -q --no-tags "$school" "$active_ref"
    parent=$(git rev-parse FETCH_HEAD)
  fi
  local first_import
  first_import=$(git log --format=%H --fixed-strings --grep="Imported-from: ${sources[0]}" "$parent")
  if [[ ! $first_import =~ ^[0-9a-f]{40}$ ]]; then
    echo '无法识别交付分支的第一条来源记录，请组长核对。' >&2; exit 1
  fi
  base=$(git show -s --format=%P "$first_import")
  if [[ -n $base ]]; then
    git merge-base --is-ancestor "$base" "$school_main" || { echo '交付起点不在学校 main 历史中。' >&2; exit 1; }
    history=$(git rev-list --reverse "$base..$parent")
  else
    # Preserve batches already pushed by the older, independent-root importer.
    history=$(git rev-list --reverse "$parent")
  fi
  prior=$base
  while IFS= read -r hash; do
    (( ordinal < 20 )) || { echo '学校分支已有计划外提交。' >&2; exit 1; }
    source=${sources[ordinal]}
    parents=$(git show -s --format=%P "$hash")
    actual=$(git show -s --format='%(trailers:key=Imported-from,valueonly)' "$hash")
    if [[ $parents != "$prior" || $actual != "$source" || $(git rev-parse "$hash^{tree}") != "$(import_tree "$source")" ]]; then
      echo "学校历史与源码清单不符：$hash。请组长核对。" >&2; exit 1
    fi
    who=${owners[round_index]}
    address=$(git show -s --format=%ae "$hash")
    if [[ ( $who == "$member" && $address != "$email" ) || ( $who != "$member" && $address == "$email" ) ]]; then
      echo '学校已有署名与本机邮箱或编号不符，请检查账号配置。' >&2; exit 1
    fi
    for index in 1 2 3; do
      if [[ $index != "$who" && ${member_emails[index]} == "$address" ]]; then echo '两个组员使用了相同的作者邮箱。' >&2; exit 1; fi
    done
    if [[ -n ${member_emails[who]} && ${member_emails[who]} != "$address" ]]; then echo '同一组员的作者邮箱发生变化。' >&2; exit 1; fi
    member_emails[who]=$address
    prior=$hash
    ordinal=$((ordinal+1))
    if (( ordinal == ends[round_index] )); then round_index=$((round_index+1)); fi
  done <<< "$history"
  if (( round_index == 0 || ordinal != ends[round_index-1] )); then
    echo '学校分支未停在计划的轮次终点，请组长核对。' >&2; exit 1
  fi
  completed=$round_index
  if [[ $active_ref == "$legacy_ref" ]]; then
    git push --no-follow-tags "$school" "$parent:$ref"
    echo "dev 已接续旧分支的第 $completed 轮。"
  fi
}

waiting=''
while true; do
  read_progress
  (( completed < last )) || break
  next=$((completed+1))
  if (( only != 0 && only != next )); then echo "当前应先完成第 $next 轮。" >&2; exit 1; fi
  if [[ ${owners[completed]} != "$member" ]]; then
    if [[ $waiting != "$next" ]]; then echo "等待 ${owners[completed]} 号完成第 $next 轮。"; waiting=$next; fi
    sleep 60
    continue
  fi
  first=0
  if (( completed )); then first=${ends[completed-1]}; fi
  for ((j=first; j<ends[completed]; j++)); do
    source=${sources[j]}
    args=()
    if [[ -n $parent ]]; then args=(-p "$parent"); fi
    subject=$(git show -s --format=%s "$source")
    tree=$(import_tree "$source")
    parent=$(git commit-tree "$tree" ${args[@]+"${args[@]}"} -m "$subject" -m "Imported-from: $source")
  done
  git push --no-follow-tags "$school" "$parent:$ref"
  read_progress
  (( completed >= next )) || { echo '学校分支未确认本轮提交。' >&2; exit 1; }
  echo "学校已确认第 $next 轮。"
done
echo "本人的批次已完成。学校分支 ${ref#refs/heads/}，终点 $parent。"

if $merge; then
  [[ -n $base && $completed == 7 ]] || { echo '自动合并需要七轮完成且 dev 与 main 有共同历史，请查看指南。' >&2; exit 1; }
  git fetch -q --no-tags "$school" refs/heads/main
  if ! git merge-base --is-ancestor "$parent" FETCH_HEAD; then
    CS207_GITLAB_TOKEN=$api_token python3 scripts/merge-school-dev.py "$parent"
    git fetch -q --no-tags "$school" refs/heads/main
    git merge-base --is-ancestor "$parent" FETCH_HEAD || { echo 'main 尚未包含经核对的 dev 提交。' >&2; exit 1; }
  fi
  echo "已核验：学校 main 包含 dev 的全部 20 条提交（dev 终点 $parent）。"
elif (( completed == 7 )); then
  echo '七轮已完成。可由组长运行 --auto 1 --merge，或按指南提交 dev → main 合并请求。'
fi
