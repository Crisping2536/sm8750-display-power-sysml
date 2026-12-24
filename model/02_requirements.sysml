package DisplayPowerRequirements {
    doc /*
     * Module 2: Requirements Hierarchy & Quantitative Constraints (MOP / TPM).
     * INCOSE 5th Ed / ISO 29148: System Requirements Definition & Decomposition.
     *
     * 需求递归分解结构：
     *   顶层系统需求 (R1–R5) -> 四层子系统需求：
     *     - SR_PANEL (硬件面板层：Command Mode + GRAM + TE + DCS 切频)
     *     - SR_POLICY (用户态策略层：SurfaceFlinger + DisplayModeDirector + HWC Idle Timer)
     *     - SR_SDE (内核显示驱动层：sde_encoder_phys_cmd idle_pc + DSI ULPS + 瞬时唤醒)
     *     - SR_POWER (SoC 电源与互联层：ICC 带宽清零 + MDSS GDSC 断电 + DDR 降频释放)
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== 1. Top-Level System Requirements ==================== */

    requirement def R1_StaticPanelSelfRefreshCollapse {
        doc /* R1：屏幕画面静止超过空闲阈值后，系统必须转入面板片上 GRAM 自刷新并关闭 SoC 显示子系统供电。 */
    }

    requirement def R2_SeamlessDynamicRefreshScaling {
        doc /* R2：系统必须依据触控活动、前台帧率与应用投票动态切换刷新率（144/120/90/60/50/48/30 Hz），且过程无黑屏闪烁。 */
    }

    requirement def R3_DdrBandwidthFloorRelease {
        doc /* R3：显示空闲态下必须彻底撤销 DPU 对 RPMh/ICC 的内存带宽投票，使 LPDDR5X 从 1708 MHz 释放至低频（<= 547 MHz）或自刷新。 */
    }

    requirement def R4_ImperceptibleWakeLatency {
        doc /* R4：从 idle_pc 休眠态恢复首帧输出的总延迟必须小于 120 Hz 单帧周期（8.33 ms），保证交互肉眼无感。 */
    }

    requirement def R5_TearFreeAndZeroUnderrun {
        doc /* R5：活跃扫描、无缝切频与唤醒首帧均须严格对齐面板 TE 信号并满足扫描带宽下限，禁止画面撕裂与 DPU 欠载（underrun）。 */
    }

    /* ==================== 2. Subsystem Requirements ==================== */

    package SR_PANEL_Baseline {
        requirement def SR_PANEL_01_CommandModeGramRetention {
            doc /* SR-PANEL-01：面板工作在 MIPI-DSI Command Mode（intf_mode=2），DDIC 内置 GRAM 在主机停发数据后持续自主刷新画面。 */
            attribute activeWidthPx : Integer = 3392;
            attribute activeHeightPx : Integer = 2400;
            attribute dsiLinkCount : Integer = 2;
            require constraint { activeWidthPx == 3392 and activeHeightPx == 2400 and dsiLinkCount == 2 }
        }

        requirement def SR_PANEL_02_TeSyncFeedback {
            doc /* SR-PANEL-02：面板必须通过专用 TE（Tearing Effect）引脚向 SoC 上报垂直消隐脉冲，同步帧传输起点。 */
        }

        requirement def SR_PANEL_03_DcsSeamlessRateSwitch {
            doc /* SR-PANEL-03：DDIC 必须支持在 TE 间隙接收厂商 DCS 命令动态切换内部刷新频率，无需熄屏重启链路。 */
        }
    }

    package SR_POLICY_Baseline {
        requirement def SR_POLICY_01_ContentAwareRateVoting {
            doc /* SR-POLICY-01：DisplayModeDirector 必须融合触控事件、视频帧率（24/30/60fps）与应用投票，实时输出最优目标刷新率。 */
            attribute minRefreshHz : Integer = 30;
            attribute maxRefreshHz : Integer = 144;
            require constraint { minRefreshHz >= 24 and maxRefreshHz <= 144 }
        }

        requirement def SR_POLICY_02_IdleTimerDetection {
            doc /* SR-POLICY-02：当无新图层提交持续超过设定 Idle Timer（70–1000 ms）时，HWC 必须合并单层并通知内核进入显示空闲态。 */
            attribute idleThresholdMs : Integer = 100;
            require constraint { idleThresholdMs >= 70 and idleThresholdMs <= 1000 }
        }
    }

    package SR_SDE_Baseline {
        requirement def SR_SDE_01_StopTeKickoffOnIdle {
            doc /* SR-SDE-01：收到空闲触发后，sde_encoder_phys_cmd 必须停止响应 TE 发起帧 Kickoff，将画面维持移交面板 GRAM。 */
        }

        requirement def SR_SDE_02_DsiUlpsAndPhyGate {
            doc /* SR-SDE-02：停扫后必须将双路 MIPI-DSI 链路切入 ULPS 超低功耗态，并关闭 DSI PHY 与 PLL 时钟。 */
        }

        requirement def SR_SDE_03_FastAtomicWakeRestore {
            doc /* SR-SDE-03：新帧 atomic commit 到来前必须在 8.33 ms 内完成 MDSS 上电、时钟恢复、退出 ULPS 与下一 TE 首帧 Kickoff。 */
            attribute wakeLatencyMs : Real = 4.5;
            require constraint { wakeLatencyMs < 8.33 }
        }
    }

    package SR_POWER_Baseline {
        requirement def SR_POWER_01_ZeroIccVoteOnIdle {
            doc /* SR-POWER-01：进入 idle_pc 后必须撤销 DPU core_clk 并将显示 ICC 内存带宽投票（原 ~5.5–6.0 GB/s）清零。 */
            attribute idleDisplayBwKbps : Integer = 0;
            require constraint { idleDisplayBwKbps == 0 }
        }

        requirement def SR_POWER_02_MdssGdscPowerCollapse {
            doc /* SR-POWER-02：完成时钟与带宽撤销后，必须通过 pm_runtime_put 关闭 MDSS/DPU 电源域（GDSC 断电）。 */
        }

        requirement def SR_POWER_03_DdrLowFreqRelease {
            doc /* SR-POWER-03：撤销显示高带宽投票后，LPDDR5X 在无其他高票阻塞时必须可回落至 <= 547 MHz 或进入 LPM 自刷新。 */
            attribute idleDdrFreqMHz : Integer = 547;
            attribute activeDdrFloorMHz : Integer = 1708;
            require constraint { idleDdrFreqMHz <= 547 and activeDdrFloorMHz >= 1708 }
        }
    }

    /* ==================== Spec42 Views ==================== */

    view requirementsOverview : GeneralView {
        doc /* 顶层系统需求与四层子系统需求分解图 */
        expose DisplayPowerRequirements::**;
    }
}
