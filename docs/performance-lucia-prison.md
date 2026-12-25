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

## 社区实验二进制 AlchemistVI v2 的独立评估

按用户要求继续推进了此前只停在按需编译阶段的 `Lebrontosaur/AlchemistVI` v2。它使用独立目录、独立profile和缓存，不改官方V20/Dec23、不代替稳定预设。主程序SHA-256 `4fe8d615…`；启动脚本内置RT Lite、workers8、自定义shader替换、XeSS Quality/FG4x等调优，并额外绑定P核`0xFFF`。

### 首次编译与最佳成功结果

- 启动器全量预热约8.35万条，12/24进程实测仅约3.5条/秒，全量需数小时，故改为按需只编译实际使用项。
- 首次全新进程按需编译约25分钟才进入稳定实机；持久缓存从旧的部分缓存增长到约5003文件/826MiB。
- 首次冷进程后段84.68秒采样：真实均值19.5、中位20、稳态19.78、范围13–20；FG `shown/frame=4.00`、failed0，GPU约99%忙、CPU preparing约6–8ms、设备丢失0。
- 用户截图确认实机静态幽暗牢房场景显示 `20(79)fps / 50.8ms`，XeSS Quality67%＋XeSS4x，VRAM约9.5/15.1GiB；画面为Lucia与窗外橙衣囚犯，光照正常。

### 全新进程复测矩阵

| 轮次 | 启动方式 | 75秒真实帧/稳态 | FG生成 | 结果 |
|---|---|---:|---|---|
| 首次冷进程后段 | RTgi/FG4x默认，独立profile，P核绑定 | 19.5 / 19.78 | shown4x，≈78fps | 稳定采样，但首次按需编译约25分钟 |
| R5 | 全新进程，自动从入世点采样 | 16.5 / 16.05，min1 | 4x | 入世后约23秒实时编译3个compute，等待4.6s与6.4s，大卡顿，淘汰 |
| R6 | 补完compute后的全新进程 | 19.41 / 19.23，min2 | 4x | 又触发少量首次mesh/pixel编译约0.4–1.6s，有短卡顿 |
| **R7** | 再补完mesh/pixel后的全新进程 | **19.58 / 19.47，min11，max25，draws约3041** | **4x，≈78fps** | 完整75秒，仅t≈24s一次273ms新mesh/pixel加载导致短降至11fps，无大卡顿、无fault |
| R8 | R7后再全新重启 | 前58秒均值约19.4 | 4x | **58秒时`0x887A0006`设备挂起，整轮失败** |
| R9 | 错误地仍启用RTgi（启动器开关顺序问题） | 前27.6秒均值约19.3 | 4x | **27.6秒设备挂起，整轮失败** |
| R10 | 真正`--no-rt`（RT Off）全新进程 | 12.65 / 12.36，min8，max17 | 4x | 完整75秒稳定，但低于T63的14.9，说明高帧依赖其RTgi定制路径 |

### 结论

AlchemistVI v2证明这台A770/Win10机器的真实帧上限**至少可以到19.5–20fps**，生成显示约78–80fps，优于我们官方/Dec23 RT Off稳定预设的14.8–14.9/59fps约32%。但多次独立重启中仍有2次GPU挂起以及少量实时管线加载卡顿；RT Off又只有12.65fps。因此它目前是**性能上限实验候选，不是稳定推荐预设**：T63/T66保持最大稳定性能，T72保持用户认可的均衡预设。若继续研究该fork，需要逐场景把缓存补齐并定位/剔除导致随机挂起的具体RT-Lite管线，不能把一次冷进程的好成绩当作长期稳定。

### 后续：源码防护＋关闭FG得到三次连续稳定的新性能预设

下载AlchemistVI v2公开源码包（解包顶层`Lebrontosaur-AlchemistVI-19377ab`）核对发现，随附启动器为A750省开销明确设了`MESH_REST=0`与`LARP_INTEL_MESH_SKIP=0`，而源码/Intel说明记载Arc Alchemist在mesh管线保持绑定后执行其他工作可能`0x887A0006`，恢复rest/mesh-skip可防护。另查本机`TdrDelay=60`、`TdrDdiDelay=60`已高于默认值，不是Windows 2秒超时。

测试矩阵（均为全新AlchemistVI进程，四hash通过子进程launch行核实，75秒自动窗口）：

| 轮次 | 配置变化 | 真实均值/稳态/min–max | 结果 |
|---|---|---|---|
| R14 | 原启动器＋skip4，无rest/skip防护 | 前16.3秒avg约19.5 | 16.3秒退出，`0x887A0006`，失败 |
| R15 | 加`--dred`抓面包屑 | 11.12 / 10.9，min8 | DRED显著放慢并改变时序，75秒没复现挂起、无可用面包屑；不作性能成绩 |
| R16 | `run_stable_test.cmd`：恢复`MESH_REST=1`(Bind)＋`LARP_INTEL_MESH_SKIP=1`，仍FG4x | **19.87 / 19.87，14–25** | 完整75秒，fault0 waits0；日志显示最高约60次rest bind/帧，并拒建已知危险mesh `0c6c5a3a58e6616b`；性能未掉 |
| R17 | 同上，独立新进程 | **20.03 / 19.87，12–26** | 完整75秒，fault0 waits0 |
| R18 | 同上，独立新进程 | 前45.8秒avg19.79 | **45.8秒`0x887A0006`退出**，证明FG4x下防护仍不足 |
| R19 | 更强`MESH_REST=draw`＋`MESH_REST_DIRECT=1`＋`MESH_FENCE=1`，FG4x | 15.24 / 14.91，8–22 | 完整75秒，但dummy draw/每次屏障代价约5fps，失去意义 |
| **R20** | **Bind防护＋skip4＋`--no-fg`关闭FG** | **20.52 / 20.57，14–24** | **完整75秒，fault0 waits0** |
| **R21** | 同上，独立新进程 | **20.26 / 20.42，13–25** | **完整75秒，fault0 waits0** |
| **R22** | 同上，独立新进程 | **20.53 / 20.63，14–26** | **完整75秒，fault0 waits0** |

最终新增**AlchemistVI v2 RTgi稳定性能预设（关闭FG）**：连续3/3次全新启动、共225秒验证，真实均值20.26–20.53、中位21、稳态20.42–20.63、draws约2990–3010；无管线等待/设备故障。比T63的14.76–14.91真实帧高约36–38%。它没有生成帧，显示帧率等于约20.3；若优先真实帧/输入响应且能接受20fps显示，这是当前最好；若要60–80显示平滑度，FG-on仍只算实验/不能长期推荐。

可复现封装在隔离目录：`F:\AlchemistVI-v2\AlchemistVI-v2-win64\run_a770_stable_nofg.cmd`（内部调用测试过的`run_stable_test.cmd`，设置skip4与独立profile）；需由启动器将进程P核亲和设为`0xFFF`。配置记录：`F:\V20-Alchemist\analysis\deliverables\alchemistvi_v2_a770_stable_nofg.json`。边界：这是多个75秒冷启动复验，不是数小时全流程soak；官方V20/Dec23及T63、T72保存不动。

### 再推进：FG2x修回复验，3x/4x仍不稳定

针对“FG很重要、能否再修”，继续从运行中动态编译与FG压力入手：

- 对齐R8/R14/R18等FG挂起日志：崩溃前最后600行分别有92/96/96条运行中创建管线记录；noFG三轮0故障。相关性明确，但DRED关闭的挂起不能100%归因于编译。
- 新隔离启动器`run_stable_fg_pipefix_test.cmd`恢复`LARP_KEEP_DRAWN_PIPELINES=1`（保留先前请求的图形管线；首次运行日志显示常驻1816条）、`LARP_KEEP_WORLD_LOAD=1`、`LARP_PRELOAD_THREADS=1`（动态编译串行），另保留mesh-rest Bind、Intel mesh拒建列表与skip4。
- **FG4x＋管线修复**：R23完整75s但有一次1127ms首次mesh/pixel等待，avg19.69；R24 clean avg19.61/steady19.38/waits0；R25 clean avg19.37/steady19.15/waits0；**R26第4次38.9s `0x887A0006`**。因此4x仍不稳定。
- **FG3x＋管线修复**：R31在46.0s `0x887A0006`，仍不稳定。
- **FG2x＋管线修复：5/5个全新进程均完整75秒、无设备丢失**：

| 轮次 | 真实均值 | 中位 | 稳态 | min–max | 备注 |
|---|---:|---:|---:|---:|---|
| R27 | 20.32 | 20 | 20.51 | 11–26 | 最低仅在最初启动样本 |
| R28 | 20.58 | 21 | 20.45 | 14–26 | waits0 faults0 |
| R29 | 19.28 | 19 | 18.93 | 0–25 | t26.5s三个未缓存compute 422ae0b8…/41217059…/043df98b…串行编译造成一次卡顿，之后已缓存 |
| R30 | 20.57 | 21 | 20.68 | 9–26 | 最低仅启动样本；waits0 faults0 |
| R32 | **20.85** | **21** | **20.61** | **15–26** | waits0 faults0 |

FG2x日志每轮稳态`shown/frame=2.00, failed=0`，生成显示约**40–42fps**；真实帧20.3–20.9，甚至略高于FG4成功轮。**结论：FG2x是已修复且可重复的稳定带FG档位；FG3x/FG4x仍会随机挂起，未攻克。** R29说明串行编译对稳定性有取舍但会放大首次未缓存管线的卡顿，缓存补齐后的R30/R32干净。五次都只覆盖固定序章窗口（合计375秒），不是小时级全流程soak。

首选带FG封装：`run_a770_stable_fg2x.cmd`；完整证据：`F:\V20-Alchemist\analysis\deliverables\alchemistvi_v2_a770_stable_fg2x.json`。若更重视绝对稳定保底，noFG版本仍在；若需要60–80显示帧，当前仍只有不稳定的3x/4x候选，不能作为长期预设。
