#!/usr/bin/env bash
# 在隔离的临时 Git 仓库中验证漏检场景，只使用合成数据。
set -euo pipefail
check="$(git rev-parse --show-toplevel)/scripts/check-repo-hygiene.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
cd "$tmp"
git init -q

expect_rejection() {
    local log
    if log=$("$check" 2>&1) || [[ $log != *"$1"* || $log == *dummy_value* ]]; then
        echo "检查结果异常: $1" >&2
        exit 1
    fi
}

cat > secrets.yaml <<'YAML'
example: ENC[AES256_GCM,data:abc,iv:abc,tag:abc,type:str]
sops:
  mac: ENC[AES256_GCM,data:abc,iv:abc,tag:abc,type:str]
  age:
    - recipient: age1example
      enc: BEGIN AGE ENCRYPTED FILE
YAML
git add secrets.yaml
"$check"

# 工作区恢复正常也不能掩盖暂存的明文。
echo 'nested: [dummy_value]' >> secrets.yaml
expect_rejection '工作区 SOPS 结构异常'
git add secrets.yaml
sed -i '$d' secrets.yaml
expect_rejection '暂存区 SOPS 结构异常'
git add secrets.yaml

printf 'ghp_%032d\n' 0 > sample
git add sample
echo clean > sample
expect_rejection '暂存区 存在疑似凭据'
git add sample

echo '*.key' > .gitignore
touch 'example file.key'
git add -f 'example file.key'
expect_rejection '危险文件: example file.key'
echo "仓库检查回归测试通过"
