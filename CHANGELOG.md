# 变更记录

本文件记录用户可见的改动。格式参考 Keep a Changelog，版本号使用语义化版本。

## [1.0.0] - 2026-12-22

### 新增

- 通用自适应教学 skill `teach-me`，仅在用户显式调用 `/teach-me` 时启用。
- 诊断式教学循环、可切换的教学方法工具箱、worked example、最小实验和迁移检查。
- 持续更新的学习者画像与方法日志，存放于用户数据目录 `~/.dsh/teach-me/`。
- 反谄媚与诚实反馈规则，区分观察、推断、待验证假设和事实。
- 可选案例包 `cases/mage-vl-jetson.md`，记录 Jetson 16GB 上部署与测试 Mage-VL-AWQ 的真实问题卡。
- 统一安装脚本 `scripts/install.sh`，支持默认安装、指定技能根目录和旧版本备份。
- 本地校验脚本 `scripts/validate.sh` 与 GitHub Actions 工作流 `.github/workflows/validate.yml`。
- 贡献流程文档 `docs/CONTRIBUTING.md`。

### 安全与隐私

- 技能目录不包含个人学习画像、方法日志、密钥或内部日志。
- 安装脚本不会修改个人数据目录。
