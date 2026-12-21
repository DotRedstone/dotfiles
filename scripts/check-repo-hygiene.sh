#!/usr/bin/env bash
# 提交前检查暂存区及工作区。日志只报告文件名，不打印匹配内容。
set -euo pipefail
root=$(git rev-parse --show-toplevel)
cd "$root"
for tool in jq yq; do
    command -v "$tool" >/dev/null || { echo "需要 jq 和 yq-go v4" >&2; exit 1; }
done

failed=0
check_pattern() {
    local label=$1 pattern=$2
    shift 2
    if git grep -IlE "$@" -e "$pattern" -- "${paths[@]}"; then
        echo "$label" >&2
        failed=1
    else
        # git grep 的 1 表示无匹配，其他错误不得当作通过。
        local status=$?
        if (( status != 1 )); then exit "$status"; fi
    fi
}

secret_pattern='BEGIN ((OPENSSH|RSA|DSA|EC|AGE|ENCRYPTED) )?PRIVATE KEY|AGE-SECRET-KEY-1[0-9A-Z]{20,}|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]+|sk-[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{20,}'
for view in 暂存区 工作区; do
    args=()
    if [[ $view == 暂存区 ]]; then args=(--cached); fi
    paths=(modules/system/persistence/)
    check_pattern "$view 存在禁止的持久化路径" '"/(etc/(shadow|passwd|group|gshadow)|var/log)"' "${args[@]}"
    paths=(.)
    check_pattern "$view 存在疑似凭据" "$secret_pattern" "${args[@]}"
done

# 仅验证当前 age 策略及密文结构，不使用私钥。多文档、空内容和明文值均拒绝。
check_sops() {
    yq -o=json '.' - 2>/dev/null | jq -es '
      def encrypted:
        type == "string" and test("^ENC\\[AES256_GCM,data:[^,]+,iv:[^,]+,tag:[^,]+,type:[a-z]+\\]$");
      def protected:
        if type == "object" or type == "array"
        then length > 0 and all(.[]; protected)
        else encrypted end;
      length == 1 and (.[0] |
        (.sops.mac | encrypted) and
        (.sops.age | type == "array" and length > 0 and
          all(.[]; (.recipient | startswith("age1")) and (.enc | contains("BEGIN AGE ENCRYPTED FILE")))) and
        (del(.sops) | protected))
    ' >/dev/null 2>&1
}

dangerous_name() {
    case "${1##*/}" in
        .env.example) return 1 ;;
        .env|.env.*|*.pem|*.key|*.agekey|keys.txt|*.decrypted.yaml|*.plain.yaml|*.dec.yaml|result|result-*) return 0 ;;
        *) return 1 ;;
    esac
}

# 使用 NUL 分隔路径；已强制添加的忽略文件也在检查范围内。
files=$(mktemp)
trap 'rm -f "$files"' EXIT
git ls-files -z --cached --others --exclude-standard > "$files"
while IFS= read -r -d '' file; do
    if dangerous_name "$file"; then
        echo "危险文件: $file" >&2
        failed=1
    fi
    case "$file" in
        secrets.yaml|secrets/*.yaml|servers/secrets/*.yaml|secrets/*.yml|servers/secrets/*.yml)
            if git ls-files --error-unmatch -- "$file" >/dev/null 2>&1 &&
                ! git show ":$file" | check_sops; then
                echo "暂存区 SOPS 结构异常: $file" >&2
                failed=1
            fi
            if [[ -f $file ]] && ! check_sops < "$file"; then
                echo "工作区 SOPS 结构异常: $file" >&2
                failed=1
            fi
            ;;
    esac
done < "$files"

git ls-files -z --others --ignored --exclude-standard > "$files"
while IFS= read -r -d '' file; do
    if dangerous_name "$file"; then echo "已忽略的危险文件: $file" >&2; fi
done < "$files"

if (( failed )); then exit 1; fi
echo "仓库检查通过"
