# 案例包：Jetson 16G 上部署 Mage-VL-AWQ 的排错实录

> 这是 `teach-me` 的一个可选教材，不是技能的核心依赖。核心教学能力不绑定 Mage-VL 或 Jetson；以后可以替换成其他案例包或用户自己的主题。
>
> 事实来源：2026-12-21 至 2026-12-22 在 Jetson Orin NX 16GB 上的实际部署、测试和日志。数字是当时的观测值，不是任何环境下的固定常量。未验证的边界在最后一节单独标出。

## 背景

- 设备：NVIDIA Jetson Orin NX 16GB，JetPack 6.2 / L4T 36.4.3，Ubuntu 22.04.5，Python 3.10.12；系统 PyTorch `2.5.0a0`，CUDA 12.6。
- 可用内存：检查时约 7.4 GiB 可用，swap 约 7.6 GiB；后台有 P-OCR-VL 等进程，资源不是独占的。
- 模型：`sahilchachra/Mage-VL-AWQ`，约 5B 参数级的多模态模型（Mage-ViT + Qwen3-4B，自定义 `mage_vl` 架构），语言模型 AWQ W4A16 量化，视觉部分 BF16，`compressed-tensors` 格式，group size 128。
- 目标：在 Jetson 上对不超过 30 秒的视频做中文理解，输出文本；最初考虑 vLLM + Docker，最后使用独立的 Python venv + Transformers 离线推理。
- 最终模型文件：`model.safetensors` 为 4,090,540,912 字节；SHA-256 为 `d4eea8fd90dc98a66274e189dc7faae1cd9b54c1c09105ae2a16408e59573df5`。基础模型推理不需要的 `streammind_gate.safetensors` 与 `neural_codec` 被跳过。

## 问题卡 A：方案选型，不是所有“热门方案”都能用

**现象与证据**

- 模型卡说明 vLLM 尚未实现 `mage_vl` 架构。
- 设备上检查不到 Docker/Podman 等容器运行时，且密码保护的 `sudo` 不适合作为开发默认前提。
- 目标只需一个命令行推理脚本，不追求服务化。

**决策**

放弃 vLLM + Docker，改用独立 venv + Transformers 离线推理；venv 通过 `--system-site-packages` 复用系统已有的 CUDA 版 PyTorch。

**验证**

环境检查确认 Python、PyTorch、CUDA 可用；后续模型加载和中文生成成功。

**可迁移原理**

先确认约束和依赖事实，再选技术路线；“模型支持什么框架”和“机器上有什么工具”是并列约束，不是可以忽略的细节。

**可以问学习者**

如果只看到“AWQ 模型”，你会先假设它能在 vLLM 上跑吗？接下来你会查哪两件事？

---

## 问题卡 B：pip 依赖冲突，先读依赖关系再改版本

**现象与证据**

最初准备 `transformers==5.12.1` 与 `compressed-tensors==0.14.0` 时，pip 报依赖冲突；`transformers 5.12.1` 要求 `compressed-tensors>=0.15.0`。系统 PyTorch 是 2.5.0，不能随便升级到会破坏 Jetson CUDA 栈的新 Torch。

**处理**

选用 `compressed-tensors==0.15.0`；重新安装后 `transformers` 与 `compressed-tensors` 可以导入，PyTorch 保持系统版本。

**验证**

在 venv 中成功导入 `transformers`、`compressed_tensors` 与模型远程代码，后续完成推理。

**可迁移原理**

依赖解析是多边约束：包版本、Torch/CUDA、Python 版本和远程模型代码要同时满足。冲突时先找到“谁要求了什么”，不要只盯着最新版本或盲目 `--no-deps`。

**可以问学习者**

“升级 compressed-tensors”和“升级 Torch”都能消除冲突，为什么这里优先选前者？你会用什么证据确认这个选择安全？

---

## 问题卡 C：模型文件不是越全越好，先确认推理真正需要什么

**现象与证据**

- 从 Hugging Face 镜像下载速度较慢；在 ModelScope 找到同名模型仓库，使用多连接下载后达到约 3.6 MB/s，随后传输到 Jetson。
- 仓库里除了模型权重还有 `streammind_gate.safetensors`（约 1.07 GB）和 `neural_codec` 等文件。
- 本次只做视觉语言理解，配置与模型实现检查后，基础 `MageVLForConditionalGeneration` 不需要这些额外权重；跳过它们仍能完成加载和生成。
- 下载完成后用 SHA-256 校验模型文件，Jetson 上的哈希与预期一致。

**可迁移原理**

“更大/更多文件”不等于“必须全部下载”。先读模型架构、加载入口和配置，确认依赖，再决定下载范围；下载后做完整性校验。

**可以问学习者**

直接删掉文件是危险的。你会怎样在下载前判断哪些文件可以跳过，又怎样验证没有影响推理？

---

## 问题卡 D：torchaudio 与视频任务无关，却能让整条导入链失败

**现象与证据**

完整导入时报错，核心是：

```text
OSError: .../site-packages/torchaudio/lib/libtorchaudio.so:
undefined symbol: _ZN5torch8autograd15AutogradContextC1ERNS_6dynamo8autograd10PackedArgsE
```

用户级 `torchaudio` 与系统 PyTorch 2.5.0 存在 ABI 不匹配；而 Transformers 的 `modeling_utils` 在导入时经过 `loss_rnnt`，后者会导入 `torchaudio`。这个任务只处理视觉，不需要音频。

**处理**

在导入 Transformers 之前执行 `sys.modules["torchaudio"] = None`，让 `is_torchaudio_available()` 判定不可用，并跳过对不兼容 `torchaudio` 的导入；没有升级系统 PyTorch，也没有为视频任务安装音频栈。

**验证**

导入链恢复，`transformers` 可加载，视频预处理与生成成功。

**可迁移原理**

报错位置不一定是问题来源。要区分“缺失的功能”和“不必要的可选依赖被提前导入”；修复应尽量局限在应用层，并验证没有破坏真正需要的功能。

**可以问学习者**

“pip uninstall torchaudio”可能也能消除报错。它在系统或用户级环境里有什么风险？为什么这里选择在脚本内部屏蔽模块？

---

## 问题卡 E：系统 Torch 太旧带来的两个 API 兼容问题

**现象与证据**

1. `AttributeError: module 'torch.nn' has no attribute 'Buffer'`：`compressed-tensors` 的代码使用了新 Torch 才有的 `torch.nn.Buffer`。
2. `TypeError: scaled_dot_product_attention() got an unexpected keyword argument 'enable_gqa'`：Transformers 使用了 PyTorch 2.5 的 SDPA 不认识的 `enable_gqa` 参数。

**处理**

在应用入口做最小兼容处理：

- 若 `torch.nn` 没有 `Buffer`，将 `torch.nn.Buffer` 设为 `torch.Tensor`；
- 将 `transformers.integrations.sdpa_attention.use_gqa_in_sdpa` 设为恒返回 `False` 的兼容函数（当前模型在该环境下不需要 GQA 的那条路径）。

**验证**

两个报错消失，模型成功加载并生成中文回答；兼容处理仅在脚本进程中生效。

**可迁移原理**

修复可以发生在不同层次：升级底层库、降级模型库、或做最小的 API 垫片。选择前要问：环境是否允许升级？这个兼容差异是否影响当前功能？补丁的范围是什么？

**可以问学习者**

为什么“把 PyTorch 升级到最新版”在 Jetson 上可能比在普通 PC 上风险更大？你会怎么验证这两个垫片没有改变推理语义？

---

## 问题卡 F：加载成功却 OOM——“压缩存储”与“运行时内存”是两回事

**现象与证据**

- AWQ 权重文件约 3.9 GB，但模型完全反量化后以 BF16 表示，权重本身约为 9.54 GB。
- `compressed-tensors` 的默认 hook 在第一次前向时触发全模型反量化；在 16 GB 共享内存的 Jetson 上，加载过程看似成功，随后系统内存压力过大，进程被杀死。
- 推理结束后观测到的显存峰值：16 帧、每帧上限 150,000 像素时约 4.66 GiB；24 帧时约 5.03 GiB。

**处理**

1. 移除整模型解压 hook，逐层处理量化线性层，让权重尽量保持 4-bit 存储；
2. 进一步把量化线性层转换为 int4 打包格式，用 `torch._convert_weight_to_int4pack` 与 `torch._weight_int4pack_mm` 在解码阶段直接做 int4 矩阵乘；
3. 只在很小的 batch（解码的 M≤8）走 int4 快速路径；预填充等较大 batch 暂用逐层反量化回退；
4. 校验：最终日志显示 `int4 快速路径 252 个，逐层反量化回退 0 个`，生成结果成功。

**实验证据**

在单个 gate 线性层（N=9728，K=2560）上：

- M=1：int4 路径约 `0.0007s`，反量化路径约 `0.0167s`；
- M=1616：int4 路径约 `0.0707s`，反量化路径约 `0.0223s`。

因此 int4 直接乘适合解码，预填充阶段未必更快；优化必须按阶段测量。

**可迁移原理**

“模型文件大小”“加载后驻留内存”“峰值显存”和“生成延迟”是不同指标。先测量，再决定延迟反量化、按层处理或改变存储格式；只看文件大小会误判。

**可以问学习者**

如果 int4 在预填充阶段更慢，为什么它仍然能改善端到端体验？你会怎样设计实验避免“只在一个 batch 情况下得出结论”？

---

## 问题卡 G：处理器配置和 token 预算，不验证就不知道默认值有多激进

**现象与证据**

- 远程代码提供的图像处理器是 `Qwen2VLImageProcessor` 一类对象；它没有直接的 `.max_pixels` 属性，像素限制藏在 `image_processor.size` 等配置结构中。
- 默认的像素上限远大于本任务需要的规模，可能导致视觉 token 数、显存和生成时间快速增加。
- 验证结果：24 帧、每帧约 150,000 像素上限时，`pixel_values` 形状为 `(13824, 768)`，`input_ids` 为 `(1, 3688)`；加入问题后 prompt 约 3,708 tokens。16 帧时 prompt 约 2,480 tokens。

**处理**

在加载处理器后显式设置图像与视频处理器的像素上限为 150,000、下限 3,136，并通过实际张量形状和 token 数验证。

**可迁移原理**

配置对象的属性名和默认值会随版本、远程代码变化。不要凭印象设置或假设；打印结构、跑小样、检查 shape 与 token 数，比读 README 更可靠。

**可以问学习者**

如果把像素上限翻倍，输入 token 会怎样变化？你会先检查哪个输出，判断会不会 OOM？

---

## 问题卡 H：30 秒不是代码硬上限，但可靠性受采样影响

**现象与证据**

- 脚本可以接受更长视频，时长本身不是硬限制；它按指定帧数均匀抽帧。
- 默认验证规模是 16–24 帧；24 帧对应约 30 秒视频。帧数不变时，60 秒视频的相邻采样点约相隔 2.5 秒，容易漏掉短事件。
- 当前方案只处理视觉帧，不处理音频。
- 目前没有实现“长视频切段 + 汇总”；更大帧数（如 48/64 帧）的显存和时间尚未在本机验证。

**可迁移原理**

“能运行”“能覆盖全部信息”“结论可靠”是三个不同层次。输入预算是资源与覆盖度的权衡；对长输入要明确降级策略。

**可以问学习者**

对 60 秒视频，你会选“固定 24 帧抽完整段”还是“切成两个 30 秒片段分别分析再合并”？两种方案各自会漏掉什么？

---

## 最小环境事实表

| 项目 | 观测 |
|---|---|
| 设备 | Jetson Orin NX 16GB，JetPack 6.2 / L4T 36.4.3 |
| Python | 3.10.12 |
| PyTorch | 2.5.0a0（系统环境） |
| 关键 Python 包 | transformers 5.12.1、compressed-tensors 0.15.0、pillow 12.3.0 |
| 模型 | Mage-VL-AWQ，AWQ W4A16，group size 128，视觉 BF16 |
| 16 帧实测 | 加载 14.8s、生成 38.7s（160 tokens，4.14 tok/s）、CUDA 峰值 4.66 GiB；可用内存 10.69→5.77 GiB |
| 24 帧实测 | 加载 11.6s、生成 42.8s（92 tokens，2.15 tok/s）、CUDA 峰值 5.03 GiB；可用内存 8.99→5.43 GiB |
| 长视频 | 可接受更长输入，但抽帧过稀；未实现分段汇总；更高帧数未实测 |

不同次运行的加载时间会受页缓存等影响；上表是当时观测，不是平台固定指标。

## 常见初学者误区（适合做诊断题）

1. “模型文件 4 GB，所以运行时只占 4 GB。”
2. “pip 冲突就升级 Torch 到最新版准没错。”
3. “报错是 torchaudio 抛出的，所以必须先修好 torchaudio 才能跑视频。”
4. “30 秒是模型的最大上下文限制，超了就不能运行。”
5. “处理器没有 `.max_pixels` 属性，所以像素无法限制。”
6. “能跑出答案就说明方案达到了原来的可靠性要求。”

## 建议的首次教学路线（可调整）

- 第 1 课：问题卡 B + G，学会“读依赖关系”和“验证实际输入预算”。
- 第 2 课：问题卡 F，学会区分存储大小、驻留内存、峰值显存和延迟。
- 第 3 课：问题卡 D/E，学会定位导入链与系统版本兼容问题。
- 第 4 课：问题卡 A/C/H，练习技术选型、最小依赖和长输入降级。

按学习者表现调整，不需要按顺序全讲；每课以“能解释、能预测、能迁移”为结束标准。
