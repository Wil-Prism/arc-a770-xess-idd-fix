# 第二案例：larp-on-arc V20 的 XeSS `code -2`（2026-12-25/26）

## 环境

- Intel Arc A770 16 GB，Windows 10 19045。
- larp-on-arc V20-Alchemist（上游 `seeo-branch` `a5c2561`），Series S 配置，RT=0。
- Intel 驱动：最初 32.0.101.8626，后升级/用 DDU 干净重装 32.0.101.9261。
- XeSS 包：larp 自带库版本 2.0.2.68；另从 Intel 官方 XeSS SDK 3.0.2 下载并核对同版本库。

## 表面现象与误导

V20 启动日志一直显示：

```text
XeSS not there: xessD3D12CreateContext failed (code -2)
...
not used: neither DLSS, FSR, DittoSR nor XeSS is there
```

最初误以为旧驱动不支持或包内库问题，但以下试验均返回 `-2`：

- V20 自带 `libxess.dll`；
- 下载 Intel 官方签名 SDK 3.0.2 库，通过 `LARP_XESS_PATH` 指向它；
- 自建更旧的 2026-12-23 `seeo-branch` `b06a818` 快照；
- 社区修改版 AlchemistVI v2（自带 Intel 官方签名库）；
- DDU 清理后重装 9261；
- Intel SDK 官方 `basic_sample_super_resolution_dx12.exe` 最小样例，弹窗：
  `XeSS-SR sample error: Unable to create XeSS context. Error code: XESS_RESULT_ERROR_UNSUPPORTED_DRIVER.`

GPU 驱动侧同时显示：

```text
driver=32.0.101.9261  xmx_enabled=true  rebar_ready=true
igdext context ext_version=4.20.0
```

所以“驱动不认识 XeSS”并不是 GPU 硬件或安装损坏。

## 关键转折

回顾 2026-10《战地6》的已验证案例后，检查本机 PnP 显示设备，发现：

```text
ROOT\DISPLAY\0001  GameViewer Virtual Display Adapter  Status=OK
ROOT\DISPLAY\0003  Todesk Virtual Display Adapter      Status=OK
```

同时：

- `UU_DisableVirtualDisplay` 计划任务处于 `Disabled`；
- `GameViewerService` 正在运行；
- 旧禁用脚本写死 `ROOT\DISPLAY\0001/0002`，而本次重新枚举的 ToDesk 是 `0003`。

因此 DDU 重装显卡驱动、重启后，虚拟显示设备仍会回来，继续破坏 XeSS；重装 GPU 驱动并不会清掉这些独立 PnP 设备。

## 修复后立即验证

动态禁用所有 `Status=OK` 的 `ROOT\DISPLAY\*` 后：

```text
activeVirtualDisplays = 0
Intel Arc A770 = OK
```

无需重启、无需改游戏文件，V20 立刻从失败变为：

```text
dlss  XeSS: ...\libxess.dll (XeSS 2.0.2, XeFX 0.0.0, XMX)
larp_gpu::xess::xell: loaded ...
larp_gpu::xess::xell: Intel Xe Low Latency sleep mode enabled
larp_gpu::dlss: upscaler: the title made its FidelityFX context
      upscaler="XeSS" ... max_render=1280x720 max_upscale=1920x1080
```

这说明 XeSS XMX 运行库、XeLL 与实际超分上下文都已成功创建。以后冷启动性能测试需另量；该记录只声称“根因确认、初始化恢复”，不混入尚未测完的帧率数字。

## 另一条独立故障：8626 驱动上的 GPU device removed

同一台 A770 在驱动 8626 上，V20 会进入场景前/后出现 `host GPU failure`、`0x887A0005/0x887A0006`，DRED 指向间接 mesh、RT 或 compute。升级到 9261 并按新驱动的缓存身份重新预热后，可连续在真实场景稳定运行，原设备丢失不再出现。

这是**驱动/编译缓存兼容问题**，与上面的 XeSS `-2` 是两个故障：

1. GPU device removed → 换新驱动并重建正确热缓存；
2. XeSS `-2` → 禁用虚拟显示适配器。

## 未采用的优化

- AMD FSR 超分能通过官方 FidelityFX SDK 2.3 运行，但叠加 FSR 2x 帧生成在 A770 上撕裂严重，未采用。
- `LARP_RT=drop` 只带来很小帧率增益，却使无直接光源的暗场几乎全黑，未采用。
- 720p 输出/较低内部渲染比例对帧率只小幅改善，说明固定几何/提交成本占比较大；先恢复 XeSS 才是主要优化。

