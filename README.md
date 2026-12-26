# SM8750 Android Display Power Management (SysML v2 / Spec42)

基于 **INCOSE Systems Engineering Handbook 5th Edition / ISO/IEC/IEEE 15288** 方法论，使用 **SysML v2 (`spec42`)** 对 OnePlus Pad 2 Pro（`OPD2413`，高通 `SM8750`）**Android 15 / ColorOS 16 / QTI SDE (`msm_drm.ko`)** 显示电源管理系统进行实测级建模。

> **v0.2.1 硬件实测基线**（提取自 `dtbo_a`、`vendor_boot_a`、`vendor_dlkm_a`、`vendor_a`、`odm_a`）：
> - 面板为 **CSOT `XN242_P_D_A0024_vid`（双路 4-lane MIPI-DSI Video Mode LCD，无片上 GRAM，DSC 1.2 8bpp，`qcom,mdss-disable-cesta-hw-sleep = true`）**；7 档 H/V Porch DFPS（`144/120/90/60/50/48/30 Hz`，恒定 `1.3626 GHz` bitclk）**零私有 DCS 切频命令**，长 VFP 消隐期支持 `bllp-power-mode` / `bllp-eof-power-mode` LP-11 降耗。
> - DPU 拓扑采用 **4-LM / 4-DSC / 2-INTF（`qcom,display-topology = <4 4 2>` Quad-Pipe）**，使 120/144 Hz 仅需 ~284/318 MHz → 落入 **`337 MHz` SVS 低压档**，同时 `vendor_boot_a` 开放 `clock-max-rate = 660 MHz`（`TURBO`）。

本仓库与 Linux 主线伴生建模仓库 **[`Crisping2536/sm8750-linux-display-power-sysml`](https://github.com/Crisping2536/sm8750-linux-display-power-sysml)** 保持严格 **1:1 四层同构与共轭端口对齐**，用于跨系统移植对照与相似度分析。

## 模型结构

| 文件 | Package | 系统工程视图与内容 |
| :--- | :--- | :--- |
| `model/01_context_opscon.sysml` | `DisplayPowerContextAndOpsCon` | 系统上下文边界（SoI vs 外部环境）、利益相关者与 4 类运行场景（OpsCon） |
| `model/02_requirements.sysml` | `DisplayPowerRequirements` | 顶层需求（R1–R5）与四层子系统需求及实测参数约束（MOP/TPM） |
| `model/03_architecture_icd.sysml` | `DisplayPowerArchitectureAndICD` | 四层逻辑/物理架构（含 4-LM Quad-Pipe / 337 MHz SVS / 660 MHz TURBO）、5 组共轭端口（ICD）与 `satisfy` 矩阵 |
| `model/04_behavior_idle_pc.sysml` | `DisplayPowerBehaviorAndStateMachine` | Video Mode 显示功耗五态状态机与 4 条核心动作流（Porch DFPS、零拷贝视频、温控/CABC、熄屏休眠） |
| `model/05_porting_modules.sysml` | `AndroidPortingReferenceModules` | 面向 Linux 移植的 4 大参考模块细化建模（含 `dtbo_a` 7 档完整 H/V Porch 时序表、BLLP 标志与 SDE/OPLUS 映射） |

## 验证与查看

```bash
spec42 check model --warnings-as-errors
```
