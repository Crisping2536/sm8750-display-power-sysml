# SM8750 Android Display Power Management (SysML v2 / Spec42)

基于 **INCOSE Systems Engineering Handbook 5th Edition / ISO/IEC/IEEE 15288** 方法论，使用 **SysML v2 (`spec42 0.65.0`)** 建模高通骁龙 8 Elite（`SM8750`）安卓平台上 **MIPI-DSI Command Mode 面板自刷新（PSR）+ 动态降刷（DFPS/VRR）+ SDE `idle_pc` 空闲断电 + RPMh/ICC DDR 带宽释放** 的端到端闭环系统。

## 模型结构

| 文件 | Package | 系统工程视图与内容 |
| :--- | :--- | :--- |
| `model/01_context_opscon.sysml` | `DisplayPowerContextAndOpsCon` | 系统上下文边界（SoI vs 外部环境）、利益相关者与典型运行场景（OpsCon） |
| `model/02_requirements.sysml` | `DisplayPowerRequirements` | 顶层系统需求（R1–R5）递归分解为四层子系统需求与量化约束（MOP/TPM） |
| `model/03_architecture_icd.sysml` | `DisplayPowerArchitectureAndICD` | 四层逻辑/物理架构分解、共轭类型化端口（ICD）互联拓扑与 `satisfy` 需求分配矩阵 |
| `model/04_behavior_idle_pc.sysml` | `DisplayPowerBehaviorAndStateMachine` | `idle_pc` 空闲断电状态机（5 态闭环）以及休眠、瞬时唤醒、无缝 DFPS 切频三条动作流 |

## 验证与查看

在安装 `spec42` CLI 与 VS Code `elan8.spec42` 扩展的环境中运行：

```bash
spec42 check .
spec42 diagram list .
```

在 VS Code 中打开任意 `.sysml` 文件，可通过 `Spec42` 侧边栏直接渲染 `GeneralView`、`InterconnectionView`、`GridView`、`StateTransitionView` 与 `ActionFlowView`。
