# Arc A770：虚拟显示适配器导致 XeSS 初始化失败

本仓库记录一台 Intel Arc A770 16 GB 机器上反复出现的 XeSS 异常、根因和修复脚本。它同时影响：

- **《战地6》**：故障启动时帧生成只剩 AMD FSR；选 XeSS 后 3D 场景缩到左上角，HUD 仍全屏。
- **larp-on-arc V20（GTA VI 兼容层）**：`xessD3D12CreateContext failed (code -2)`；Intel 官方 XeSS DX12 最小样例也报 `XESS_RESULT_ERROR_UNSUPPORTED_DRIVER`。

## 根因

**只要 Windows 中启用了任意一个虚拟显示适配器（Indirect Display Driver, IDD），本机 XeSS 初始化就会失败。**

已观察到的虚拟设备：

| PnP Instance ID | 设备 |
|---|---|
| `ROOT\DISPLAY\0000` | Microsoft Remote Display Adapter |
| `ROOT\DISPLAY\0001` | GameViewer Virtual Display Adapter（UU远程） |
| `ROOT\DISPLAY\0002/0003` | ToDesk Virtual Display Adapter |
| `ROOT\DISPLAY\0004` | Virtual Display Driver |

ToDesk 在重装/重启后可能重新枚举成不同编号。旧修复脚本只写死 `0001/0002`，因此会漏掉它。

## 已验证的修复

以管理员 PowerShell 运行：

```powershell
.\scripts\Disable-VirtualDisplays.ps1
```

它会禁用所有当前处于 `OK` 状态的 `ROOT\DISPLAY\*` 虚拟显示设备，并写本地日志。随后可用下面命令确认：

```powershell
Get-PnpDevice -Class Display |
  Where-Object { $_.InstanceId -like 'ROOT\DISPLAY\*' -and $_.Status -eq 'OK' }
```

结果应为空；只有 Intel Arc 物理显卡保持 `OK`。**重启后验证最稳妥。**

### 防止 UU/ToDesk 自动重新启用

```powershell
.\scripts\Install-AutoDisableTask.ps1
```

安装一个以 `SYSTEM` 运行的计划任务，在启动、登录及之后每 5 分钟运行一次禁用脚本。普通远程查看/操作物理屏不依赖虚拟显示适配器；如果确实需要使用“扩展虚拟屏/超级屏”，先停用该任务。

### 回滚

```powershell
.\scripts\Enable-VirtualDisplays.ps1
```

仅重新启用 GameViewer/ToDesk/Virtual Display Driver 类型的设备，不碰物理显卡和驱动。

## 修复验证

禁用当前启用的 `ROOT\DISPLAY\0001`（GameViewer）和 `ROOT\DISPLAY\0003`（ToDesk）后，无需重装驱动或游戏：

1. Intel 官方 XeSS SDK 3.0.2 的 DX12 最小样例不再报错。
2. larp-on-arc V20 启动日志从
   `XeSS not there: xessD3D12CreateContext failed (code -2)`
   变为：
   ```text
   dlss  XeSS: ...\libxess.dll (XeSS 2.0.2, XeFX 0.0.0, XMX)
   larp_gpu::xess::xell: Intel Xe Low Latency sleep mode enabled
   larp_gpu::dlss: upscaler: ... upscaler="XeSS" ... max_render=1280x720 max_upscale=1920x1080
   ```

这说明 `-2` 不是 A770 不支持 XeSS，也不是驱动安装损坏：DDU 干净重装 9261 后问题仍存在；禁用虚拟显示设备后立刻恢复。

## 与另一故障的区分

- **驱动 8626 上的 GPU device removed**：`0x887A0005/0x887A0006`，DRED 指向 mesh/RT 路径。升级到驱动 9261 并针对新驱动重新预热后可稳定进入真实场景，不再掉卡。
- **XeSS 不可用**：独立问题，由虚拟显示适配器 IDD 引起。禁用 IDD 后恢复。
- FSR 2x 帧生成在本机 A770 + V20 出现严重撕裂，不作为修复方案。
- `LARP_RT=drop` 能略提帧但会让无直接光源的场景几乎全黑，不作为修复方案。

## 目录

- [`docs/bf6-xess-case.md`](docs/bf6-xess-case.md)：2026-10 首次在《战地6》中复现并验证的经过。
- [`docs/larp-v20-case.md`](docs/larp-v20-case.md)：2026-12-25/26 在 larp-on-arc V20 上的独立复现、对照试验和根因确认。
- [`docs/performance-lucia-prison.md`](docs/performance-lucia-prison.md)：序章「露西亚在监狱」固定75秒场景的A770性能实测、完整轮次表、失败路径及最终可重复预设。
- [`scripts/Disable-VirtualDisplays.ps1`](scripts/Disable-VirtualDisplays.ps1)：动态禁用所有已启用虚拟显示适配器。
- [`scripts/Enable-VirtualDisplays.ps1`](scripts/Enable-VirtualDisplays.ps1)：回滚。
- [`scripts/Install-AutoDisableTask.ps1`](scripts/Install-AutoDisableTask.ps1)：安装开机/登录/每5分钟抑制任务。

## 隐私与安全

- 仓库只有技术记录和脚本，不含账号令牌、原始用户日志、机器用户名、截图或游戏文件。
- 脚本只改变 `ROOT\DISPLAY\*` 虚拟 PnP 显示设备的启用状态；不修改 Intel GPU 驱动、不触碰游戏文件、反作弊或网络配置。
- 若正通过 ToDesk/UU 的虚拟屏远程连接本机，禁用该虚拟屏可能中断当前远程画面；应在物理机旁操作，或确保普通物理屏远控可用。
