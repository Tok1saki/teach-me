# 贡献指南

欢迎提交问题、教学法改进、案例包和文档修正。请保持改动聚焦，不要顺便重构无关文件。

## 分支与 Pull Request

除初始发布和仓库维护者的紧急修复外，所有改动都通过功能分支和 Pull Request 合并：

1. 从 `main` 创建功能分支，例如 `feat/case-xxx`、`fix/install-script`、`docs/typo`。
2. 在分支上完成改动并本地验证。
3. 推送分支后向 `main` 提交 Pull Request，说明动机、改动内容和验证方式。
4. 等待 `validate` CI 通过并完成评审后，使用 squash merge。
5. 合并后删除功能分支。

提交信息建议使用 Conventional Commits 风格，例如 `feat(cases): add docker troubleshooting card`、`fix(install): quote target path`。

## 本地验证

在仓库根目录执行：

```bash
bash scripts/validate.sh
```

校验安装脚本：

```bash
tmp="$(mktemp -d)"
bash scripts/install.sh --target-root "$tmp"
bash scripts/validate.sh --root "$tmp/teach-me"
rm -rf "$tmp"
```

安装脚本会在临时目录创建 `teach-me/`，并校验安装后的技能文件。CI 使用同样的路径。

## 内容规则

- 主要文档使用中文；命令、报错、API 名和技术术语保留原文。
- 命令和参数必须与实际脚本或工具一致；写文档前先查看源码或 `--help`。
- 未被实际运行验证的内容必须明确标记“未验证”或“待确认”，不得写成已通过的结论。
- 不宣传某个单一教学法；新增方法要说明适用条件、退出信号和可能的误用。
- 反谄媚是硬规则：适配学习者不等于附和错误或降低标准。
- 新增案例包时保留“现象 → 证据 → 假设 → 实验 → 结果 → 原理”的结构，并区分项目事实与可迁移原理。
- 不要在核心技能中绑定某个项目、模型或设备；案例是可替换的素材。

## 隐私与数据

- 不要提交 `profile.md`、`method-log.md`、个人学习记录或会话日志。
- 不要提交密码、令牌、密钥、cookies、私有地址、内部日志或带个人信息的截图。
- 安装和更新不会覆盖 `~/.dsh/teach-me/` 下的个人数据；修改安装逻辑时也必须保持这一点。

## 修改核心规则

`SKILL.md` 中的显式调用、诚实纠错、尊重停止和隐私规则是核心约束。修改这些规则时，PR 中必须说明理由、可能的风险和对既有教学行为的影响。

## 检查清单

- [ ] 只改了与目标相关的文件
- [ ] 本地 `bash scripts/validate.sh` 通过
- [ ] 安装脚本在临时目录中安装成功
- [ ] 文档中的命令和参数与实际实现一致
- [ ] 未验证的内容已明确标注
- [ ] 未包含个人数据、密钥或内部日志
