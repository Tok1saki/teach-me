#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
用法: bash scripts/validate.sh [--root DIR]

检查 teach-me 仓库或已安装技能目录的结构与关键规则。

选项:
  --root DIR   要校验的目录（默认: 本脚本所在仓库根目录）
  -h, --help   显示帮助
EOF
}

fail() {
  echo "校验失败: $*" >&2
  exit 1
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
ROOT="$REPO_ROOT"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --root)
      [ "$#" -ge 2 ] || fail "--root 需要一个目录参数"
      ROOT="$2"
      shift 2
      ;;
    --root=*)
      ROOT="${1#*=}"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "错误: 未知参数 '$1'" >&2
      usage >&2
      exit 2
      ;;
  esac
done

[ -d "$ROOT" ] || fail "目录不存在: $ROOT"
ROOT="$(cd -- "$ROOT" && pwd)"

required_files=(
  SKILL.md
  README.md
  LICENSE
  references/teaching-methods.md
  references/adaptation-and-memory.md
  references/anti-sycophancy.md
  references/case-teaching.md
  cases/mage-vl-jetson.md
)

for rel in "${required_files[@]}"; do
  [ -s "$ROOT/$rel" ] || fail "缺少或为空: $rel"
done

for personal in profile.md method-log.md; do
  [ ! -e "$ROOT/$personal" ] || fail "仓库/安装包中不应包含个人数据文件: $personal"
done

[ "$(head -n 1 "$ROOT/SKILL.md")" = "---" ] || fail "SKILL.md 必须以 YAML frontmatter 开头"
frontmatter="$(awk 'NR == 1 { next } /^---$/ { exit } { print }' "$ROOT/SKILL.md")"
printf '%s\n' "$frontmatter" | grep -q '^name: teach-me$' || fail "SKILL.md 缺少 name: teach-me"
printf '%s\n' "$frontmatter" | grep -q '^description: ' || fail "SKILL.md 缺少 description"
printf '%s\n' "$frontmatter" | grep -q '^disable-model-invocation: true$' || fail "SKILL.md 必须禁用模型自动调用（disable-model-invocation: true）"
printf '%s\n' "$frontmatter" | grep -q '^license: MIT$' || fail "SKILL.md 缺少 license: MIT"

grep -q '/teach-me' "$ROOT/README.md" || fail "README.md 缺少 /teach-me 使用说明"
grep -q 'scripts/install.sh' "$ROOT/README.md" || fail "README.md 缺少安装脚本说明"

if grep -R -q '/home/tokisaki' "$ROOT" --include='*.md'; then
  fail "公开文档中包含个人绝对路径 /home/tokisaki"
fi

if [ -d "$SCRIPT_DIR" ]; then
  for script in "$SCRIPT_DIR"/*.sh; do
    [ -e "$script" ] || continue
    bash -n "$script" || fail "shell 语法错误: $script"
  done
fi

count=0
for file in "$ROOT"/references/*.md "$ROOT"/cases/*.md; do
  [ -f "$file" ] || continue
  count=$((count + 1))
done
[ "$count" -ge 5 ] || fail "references 与 cases 的 Markdown 文件数量不足"

echo "校验通过: $ROOT"
echo "必需文件: ${#required_files[@]}；references/cases Markdown: $count；SKILL.md 显式调用与反自动触发规则存在。"
