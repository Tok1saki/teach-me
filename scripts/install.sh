#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
用法: bash scripts/install.sh [--target-root DIR]

把 teach-me 安装到 DSH 的用户技能目录。

选项:
  --target-root DIR   指定技能根目录（默认: DSH_SKILLS_DIR 或 ~/.dsh/skills）
  -h, --help          显示帮助

环境变量:
  DSH_SKILLS_DIR      技能根目录；--target-root 会覆盖它

说明:
  - 目标位置为 <技能根目录>/teach-me/。
  - 已有的 teach-me 目录会先移动到带时间戳的备份目录。
  - 不会修改个人数据目录 ~/.dsh/teach-me/。
EOF
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
TARGET_ROOT="${DSH_SKILLS_DIR:-$HOME/.dsh/skills}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --target-root)
      if [ "$#" -lt 2 ]; then
        echo "错误: --target-root 需要一个目录参数" >&2
        exit 2
      fi
      TARGET_ROOT="$2"
      shift 2
      ;;
    --target-root=*)
      TARGET_ROOT="${1#*=}"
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

if [ -z "$TARGET_ROOT" ]; then
  echo "错误: 技能根目录不能为空" >&2
  exit 2
fi

for required in SKILL.md README.md LICENSE; do
  if [ ! -f "$REPO_ROOT/$required" ]; then
    echo "错误: 仓库缺少 $required" >&2
    exit 1
  fi
done
for required in references/teaching-methods.md references/adaptation-and-memory.md \
  references/anti-sycophancy.md references/case-teaching.md cases/mage-vl-jetson.md; do
  if [ ! -f "$REPO_ROOT/$required" ]; then
    echo "错误: 仓库缺少 $required" >&2
    exit 1
  fi
done

bash "$REPO_ROOT/scripts/validate.sh" --root "$REPO_ROOT"

mkdir -p "$TARGET_ROOT"
TARGET_ROOT="$(cd -- "$TARGET_ROOT" && pwd)"
TARGET="$TARGET_ROOT/teach-me"
STAGE_PARENT="$TARGET_ROOT"
STAGE="$(mktemp -d "$STAGE_PARENT/.teach-me-stage.XXXXXX")"
trap 'rm -rf -- "$STAGE"' EXIT

mkdir -p "$STAGE/teach-me"
cp -- "$REPO_ROOT/SKILL.md" "$STAGE/teach-me/SKILL.md"
cp -- "$REPO_ROOT/README.md" "$STAGE/teach-me/README.md"
cp -- "$REPO_ROOT/LICENSE" "$STAGE/teach-me/LICENSE"
cp -R -- "$REPO_ROOT/references" "$STAGE/teach-me/references"
cp -R -- "$REPO_ROOT/cases" "$STAGE/teach-me/cases"

BACKUP=""
if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
  BACKUP="${TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
  if [ -e "$BACKUP" ] || [ -L "$BACKUP" ]; then
    BACKUP="${BACKUP}-$$"
  fi
  mv -- "$TARGET" "$BACKUP"
  echo "已备份现有技能目录: $BACKUP"
fi

mv -- "$STAGE/teach-me" "$TARGET"
trap - EXIT
rm -rf -- "$STAGE"

bash "$REPO_ROOT/scripts/validate.sh" --root "$TARGET"
echo "安装完成: $TARGET"
echo "在 DSH 中使用 /teach-me 调用。个人数据目录 ~/.dsh/teach-me/ 未被修改。"
