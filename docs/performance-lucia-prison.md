# Arc A770 / V20：序章「露西亚在监狱」固定场景性能实测

测试日期：2026-12-25 至 2026-12-26。本文只记录脱敏后的方法与结果，不包含桌面截图、用户路径、令牌或游戏文件。

## 测试环境

| 项目 | 配置 |
|---|---|
| GPU | Intel Arc A770 16 GB |
| 驱动 | Intel 32.0.101.9261（DDU 清理后重装） |
| CPU | Intel Core i5-13490F，6P+4E，10核16线程 |
| 内存 | 32 GB DDR4-3200 |
| 系统 | Windows 10 19045 |
| 游戏 | 官方 V20-Alchemist 或由公开 `seeo-branch` 提交 `b06a818` 独立编译的对比构建 |
| 虚拟显示器 | 所有 `ROOT\DISPLAY\*` 虚拟适配器禁用；这是 XeSS 能初始化的前提，见仓库主 README |
| 输出 | 1920×1080；Series S，RT Off |

## 固定场景与采样

场景为**序章：露西亚在监狱**。自动测试器启动后等待标题菜单的平面动画（约25–30fps），发送固定 Enter；实机渲染开始后窗口真实帧降到十几帧、draw count 由个位数升至数百/数千，即以 `draws >= 100` 标记入世点。从入世起每 0.5 秒读取窗口标题中的真实 fps、帧时间与 draws，连续采样 75 秒。

每个候选均在相同检查点、相同75秒窗口测量；帧生成只改变显示帧数，不提高这里的真实 fps。测试结束后已删除所有过程截图，本报告只保留数值、文本日志与结构化的私有原始数据。

## 优化过程摘要

| 轮次 | 构建与配置 | 75秒真实帧均值 | 中位 | 稳态（10秒后） | FG成功率/生成显示估计 | 结论 |
|---|---|---:|---:|---:|---|---|
| 早期 | 官方 V20，XeSS Quality，FG关 | 7.62 | 7.2 | — | — | 优化前；Quality的XMX与提交成本拖低真实帧 |
| T47 | 官方 V20，XeSS Balanced，FG2x，低特效，显式预算 | 13.18 | 13 | 12.96 | FG2x正常；≈26fps | 对齐常见 Series S 配置，稳定 |
| T48 | T47改 XeSS Performance 0.5，FG2x | 13.71 | 14 | 13.42 | ≈27fps | 真实帧略升 |
| T49 | 关闭XeSS SR，仅请求XeSS FG | 12.40 | 12 | 12.13 | FG实际off，`shown/frame=1` | XeSS FG未启动，淘汰 |
| T50 | 官方 V20，XeSS Ultra Performance 0.333，FG2x | 13.76 | 13 | 13.31 | ≈27.5fps | 继续降内部分辨率收益已近零 |
| T51 | T50改 FG4x | 13.58 | 13 | 13.37 | `shown/frame≈4.0`；≈54fps | 真实帧基本不变，显示帧翻倍 |
| T52 | T51输出1280×720 | 12.89 | 13 | 12.26 | ≈52fps | 720p输出反而下降，淘汰 |
| T53/T54 | Performance 0.5＋FG4x重复两轮 | 12.70 / 12.96 | 13 / 13 | 12.39 / 12.87 | ≈51–52fps | 稳定复现，低于Ultra0.333＋FG4x |
| T45/T46 | 关闭显式预算、自动预算路径两次试验 | — | — | — | — | 45.8秒、12秒时 `host GPU device removed`；该路径不稳定，淘汰 |
| T60 | 12月23日 `b06a818`＋Ultra Performance 0.333＋FG4x | 14.24 | 14 | 14.03 | ≈56fps | 比同配置官方V20高约0.7真实fps |
| T62 | T60＋进程仅绑定6个P核（亲和性`0xFFF`） | 14.52 | 14 | 14.29 | ≈57–58fps | 日志CPU preparing由约12.9ms降至10.9ms，正向 |
| **T63** | **T62＋`LARP_SUBRENDER_WORKERS=8`** | **14.91** | **15** | **14.69** | **`shown/frame≈4`；≈59.6fps** | **最佳；preparing约10ms，入世host样本GPU约99%，无掉卡** |
| T64 | T63＋`LARP_OPT_NARROW_INDIRECT=1` | 14.81 | 15 | 14.53 | ≈59fps | 无额外收益，不叠加 |
| T65 | T63＋`LARP_DISPATCH_OVERLAP=skinning` | 14.97 | 15 | 14.79 | ≈59.8fps | 较T63仅+0.06–0.10fps，处于波动范围；属上游已回退的实验项，不采用 |
| **T66** | **T63原样重复** | **14.76** | **15** | **14.66** | **`shown/frame≈3.96`；≈58.5fps** | **与T63一致，可重复，FG失败0，设备丢失0** |

## 最终推荐预设

- 独立构建的12月23日 `seeo-branch` 快照 `b06a818`；官方 V20 原件保持未修改。
- `Series S`、`RT=0`、1080p、低特效设置、显式显存预算（`card_budget=10240`、`stream_budget=5000`）。
- `LARP_UPSCALER=xess`
- `LARP_UPSCALER_SCALE=0.33`（XeSS Ultra Performance）
- `LARP_FRAME_GENERATION=4x`
- `LARP_FRAME_GENERATOR=xess`
- `LARP_SUBRENDER_WORKERS=8`
- 进程 CPU 亲和性 `0xFFF`（逻辑 CPU 0–11，即6个P核的12线程），正常进程优先级。
- `LARP_PERF_OVERLAY=medium`；监控开关对真实帧影响在噪声内，可保留作诊断。
- 使用官方签名 XeSS SDK 3.0.2 目录；所有虚拟显示适配器保持禁用。

可重复结果：**真实帧平均14.76–14.91fps、中位15、稳态14.66–14.69fps、最高19；XeSS-FG 4x实际约3.96–4.0 shown/frame、0 failed，对应约58–60显示fps。**两轮完整75秒均无GPU设备丢失。真实帧较优化前Quality的7.62约翻倍，较对齐参考配置的13.18约+13%；相对官方V20最佳13.51–13.58约+9%。

## 对照与边界

- **不是所有A770都会达到同样结果。** 上游[issue #18](https://git.gtahub.st/ArcVI/larp-on-arc/issues/18)报告A77016GB、i5-13400、32GB DDR5、Windows 11、驱动9261，Series S、XeSS Balanced、FG Off、RT Lite时约19.5–25.7真实fps，但1–2分钟发生 `0x887A0006`。其[issue #19](https://git.gtahub.st/ArcVI/larp-on-arc/issues/19)为未合并的自改补丁，通过丢弃4个LiteGi compute shader避免崩溃，报告约20–25真实fps、40–50+ FG2x，但仅验证早期流程且有水面/残影/雾缝等视觉问题。
- 本报告选择**官方RT Off路径下可重复稳定**的配置；没有采用未合并的RT-Lite删管线补丁。与#18/#19相比，CPU型号接近，但操作系统（Win10与Win11）、内存代际（DDR4与DDR5）及RT路径不同，不能直接视为同条件A/B。
- 当前机器上的主要剩余成本是GPU满载（约99%）与CPU提交侧。进一步提高 `LARP_SUBRENDER_WORKERS` 超过8、启用高风险CCS0异步计算，或打开已被回退的实验开关，都缺乏稳定证据，不属于推荐预设。
- 输入方法是固定菜单/过场键盘输入与只读窗口/日志监测；没有修改游戏文件、绘制覆盖层或附加调试器。已推进到的固定序章存档保留用于复现；所有过程PNG已删除。

## 复现材料

自动化脚本与逐次数据保存在本机测试工作区；公开仓库只收录脱敏方法和结果。测试器按以下逻辑执行：

1. 等标题真实菜单≥24fps且draws<100；
2. 发送固定Enter；菜单停留15秒自动重试；
3. `draws>=100`认定入世，每0.5秒记录真实fps/ms/draws/CPU/WS；
4. 75秒后停止，仅保存文本日志与JSON；截图默认关闭。

## 追加单变量对照（保持T63预设不变，负结果）

在T63/T66锁定后继续测试了四项，均未超过基线的真实14.76–14.91 / 稳态14.66–14.69：

| 追加轮次 | 单变量 | 真实均值/稳态 | 结论 |
|---|---|---:|---|
| T67/T68 | 标题设置`draw_scale=50%` | 14.65 / 14.46（有效轮T68） | 平均draws约3009未明显下降，不采用；恢复设置 |
| T69 | motion blur/lens flare/vignette/film grain off；directional shadow/lighting/hair/tessellation/tree/POM/草影降低 | 14.93 / 14.69 | 与基线相同，仅画质下降，不采用；恢复设置 |
| T70 | `LARP_ASYNC_COMPUTE_QUEUE=1`强制硬件COMPUTE队列与FG4x并行 | 14.76 / 14.54 | 75秒未崩，但无增益且处于源码标注的CCS0/RCS兼容风险路径，不采用 |

另外此前的`OPT_NARROW_INDIRECT=1`（14.81/14.53）和`DISPATCH_OVERLAP=skinning`（14.97/14.79，差0.06–0.10在噪声内）也未带来可靠收益。因而不把这些可选项写入最终预设。当前最优仍为T63的原参数、原低特效`settings.ini`与显式预算；所有试验后已恢复该配置。

### 上游刷新记录（2026-12-26 02:58北京时间）

- `seeo-branch`仍为`a5c2561`；`main`最新仅README；`arc-cointosser`新增的是独立预研代码，明确未在Arc测试、要求Win11，不适用本机Win10。
- Arc VI Launcher最新仍为v0.4.1；AlchemistVI最新release仍为v2，没有新二进制。
- AlchemistVI issue #4 下出现要求`iex (irm …)`的可疑评论，属于下载执行诱饵，不执行、不引用为技术证据。

### 上游 #19 RT-Lite 四管线修补的隔离复测

上游#19作者使用A77016GB、i5-13400、Win11，提出RT Lite (`LARP_RT=gi`) 下丢弃四个触发设备丢失/挂起的compute管线，报告约20–25真实fps。V20源码已有通用`LARP_SKIP_PIPELINES`，因此无需重建即可等价试验。使用官方V20原件并设置 `LARP_ALIAS_SHARE=0`，跳过 `1e1d0a4971e46f74,b74ef432b1989b12,e75ab410050ae3e0,b6df66af105d8b2d`。

| 轮次 | 配置 | 真实均值/中位/稳态 | 稳定性 | 判定 |
|---|---|---:|---|---|
| T71 | RT Lite＋跳过4管线，默认workers/优先级，XeSS Quality＋FG2x | 12.18 / 12 / 12.00 | 75秒完整，设备丢失0，FG失败0 | 修补确实可行且比本机官方V20 RT0 Quality 7.62高，但低于现有RT0调优14.91 |
| T72 | T71叠加8 workers、P核`0xFFF`、XeSS Ultra Performance0.33、FG4x | 12.76 / 12 / 12.44 | 75秒完整，设备丢失0 | RT Lite额外GPU成本仍大于删除管线收益，不采用 |

结论：#19修补在当前Windows10/DDR4/13490F机器上能稳定运行同一75秒窗口，但没有支持把它当作比RT0更快的方案。作者的20–25fps属于不同系统/内存条件，可能还包含不同场景或RT GI质量收益；本机实测只得到12–13真实fps且带视觉caveat，因此最终预设仍为T63/T66的RT0方案。

### 经用户观看后保留的均衡预设（T72）

用户实际观察认为T72的RT-Lite画面瑕疵相对较少，认可它作为均衡预设。因此将T72独立冻结为`balanced_rtlite`，**不替代**T63/T66性能预设：

- 官方V20原件、`LARP_RT=gi`、`LARP_ALIAS_SHARE=0`，跳过#19四个故障compute管线。
- 保留`SUBRENDER_WORKERS=8`、P核亲和`0xFFF`、正常优先级、XeSS Ultra Performance0.33＋FG4x。
- 单个完整75秒样本：真实均值12.76、中位12、稳态12.44、范围8–17；FG稳态`shown/frame=4.00`、失败0，生成显示约51fps；设备丢失0。
- 仍只有这一个固定75秒样例及上游作者的早期流程结果；后期任务、夜间水洼、残影与地平线接缝等caveat尚未由我们完整复核，不能宣称全程稳定。最大稳定性能仍是T63/T66。
