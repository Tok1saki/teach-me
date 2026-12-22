# teach-me

面向 DeepSeek Harness（DSH）的通用、自适应教学 skill。它只在用户明确调用 `/teach-me` 时启动，可以教授任意主题，不绑定具体项目。

## 设计目标

- **显式调用**：普通问答、任务执行和排错不会自动进入教学模式；`disable-model-invocation: true` 阻止模型自行加载它。
- **先诊断再教学**：先确认目标、起点和约束，再用可观察的复述、操作或作品作为理解证据。
- **方法可切换**：根据卡点和表现选择直接讲解、worked example、苏格拉底提问、最小实验、对比案例、检索练习等方法，不预设单一教学法。
- **持续适配**：在 `~/.dsh/teach-me/` 记录学习者画像和有效方法，区分观察、推断与待验证假设；不把一次表现固化成标签。
- **诚实反馈**：明确指出错误和不确定之处，不因为用户坚持或情绪变化而改写事实，拒绝空洞夸奖和谄媚式适配。
- **隐私优先**：不记录密码、密钥或无关敏感信息。

## 安装

要求：Bash。默认安装到 DSH 的用户技能目录 `~/.dsh/skills/teach-me/`。

```bash
git clone https://github.com/Tok1saki/teach-me.git
cd teach-me
bash scripts/install.sh
```

安装脚本是幂等的。已有技能目录会先移动到 `teach-me.backup.YYYYMMDD-HHMMSS` 再写入新版本；学习记录目录 `~/.dsh/teach-me/` 不会被修改。

自定义技能根目录：

```bash
bash scripts/install.sh --target-root /path/to/skills
# 或者
DSH_SKILLS_DIR=/path/to/skills bash scripts/install.sh
```

更新已安装版本：

```bash
cd teach-me
git pull
bash scripts/install.sh
```

安装完成后，如果 DSH 的斜杠菜单还没有出现 `/teach-me`，重新加载或重启 DSH。

## 使用

```text
/teach-me 教我理解分布式一致性
/teach-me 用 Mage-VL/Jetson 排错案例教我调试思维
/teach-me 带我入门 Python 虚拟环境
```

结束教学：`结束教学`、`停止 teach-me` 或 `退出教学`。

首次教学时，技能会读取或创建：

- `~/.dsh/teach-me/profile.md`：学习者画像、已验证能力和待验证假设。
- `~/.dsh/teach-me/method-log.md`：试过的方法、效果和适用条件。

这两个文件位于用户数据目录，不随本仓库分发，也不会被安装脚本覆盖。

## 仓库结构

```text
.
├── SKILL.md
├── README.md
├── LICENSE
├── CHANGELOG.md
├── cases/
│   └── mage-vl-jetson.md
├── references/
│   ├── adaptation-and-memory.md
│   ├── anti-sycophancy.md
│   ├── case-teaching.md
│   └── teaching-methods.md
├── scripts/
│   ├── install.sh
│   └── validate.sh
├── docs/
│   └── CONTRIBUTING.md
└── .github/workflows/validate.yml
```

`cases/mage-vl-jetson.md` 是一个可替换的可选教材，内容来自 Jetson 16GB 上部署和测试 Mage-VL-AWQ 的真实记录。技能本身不依赖这些文件、模型或项目环境；教学时只按当前目标挑选其中的问题卡。

## 验证

本地结构、脚本语法和关键规则校验：

```bash
bash scripts/validate.sh
```

校验已安装副本：

```bash
bash scripts/validate.sh --root "$HOME/.dsh/skills/teach-me"
```

安装脚本本身在 CI 中会被测试：它先安装到一个临时技能根目录，再对安装结果运行校验。

`validate.sh` 检查必需文件、`SKILL.md` frontmatter、显式调用开关、shell 脚本语法，以及安装脚本在临时目录中的安装结果。

## 贡献

协作流程见 [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md)：功能分支、Pull Request、CI 校验通过后合并。请勿提交个人学习画像、方法日志、密码、密钥或内部日志。

## 许可

MIT License，见 [`LICENSE`](LICENSE)。
