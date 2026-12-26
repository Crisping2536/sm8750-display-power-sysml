package DisplayPowerBehaviorAndStateMachine {
    doc /*
     * Module 4: Dynamic Behavior — Android Video Mode Display Power State Machine & Action Flows.
     *
     * 基于实测 XN242 Video Mode 面板修正后的 5 态闭环（无 Command Mode PSR/idle_pc，核心为 Porch DFPS 降刷 + 熄屏断电）：
     *   1. activeHighHz            : 120 / 144 Hz 交互高刷态
     *   2. dfpsLowHzPorchExtended  : 30 / 48 / 50 / 60 Hz Porch 扩展低刷节能态
     *   3. thermalThrottledHz      : 温控封顶态（thermallevel_to_fps: 120 -> 90 -> 60 Hz）
     *   4. dpmsBlankCollapsed      : 熄屏断电态（停扫、撤 ICC 票、MDSS GDSC 断电）
     *   5. suspendS2Idle           : 整机休眠态（DDR LPM 0xd4）
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== Trigger Events ==================== */

    attribute def ContentIdleOrLowFpsEvent {
        doc /* 触控静止超时或前台切换为 24/30/48/50/60fps 视频/阅读内容 */
    }

    attribute def TouchOrHighFpsBoostEvent {
        doc /* NT36536 触控中断或高帧率动画提交 */
    }

    attribute def ThermalGearExceededEvent {
        doc /* 整机温控等级上升触发 thermallevel_to_fps.xml 降刷上限 */
    }

    attribute def ThermalRecoveredEvent {
        doc /* 机身温度回落，解除温控帧率封顶 */
    }

    attribute def ScreenBlankEvent {
        doc /* 息屏/DPMS 关闭指令 */
    }

    attribute def ScreenWakeEvent {
        doc /* 按键/触控亮屏唤醒指令 */
    }

    attribute def SystemSuspendEvent {
        doc /* 系统进入整机挂起（s2idle / LPM） */
    }

    attribute def SystemResumeEvent {
        doc /* 系统从挂起恢复 */
    }

    /* ==================== 1. Video Mode Display Power State Machine ==================== */

    state def VideoModeDisplayPowerStateMachine {
        doc /* Android SM8750 + XN242 Video Mode 显示功耗五态闭环状态机 */

        entry; then activeHighHz;

        state activeHighHz {
            doc /* 交互高刷态（120/144 Hz, VFP=26）：全速扫描，DPU ICC 票 ~5.98 GB/s，DDR >= 1708 MHz。 */
        }

        state dfpsLowHzPorchExtended {
            doc /* Porch 扩展低刷节能态（30/48/50/60 Hz, VFP 扩至 2010–8000）：恒定 1.3626 GHz bitclk 无闪烁切换，同步下调 MDP 时钟与 ICC 带宽票。 */
        }

        state thermalThrottledHz {
            doc /* 温控封顶态：依据 thermallevel_to_fps.xml 将最高刷新率钳位至 90 或 60 Hz 并配合 CABC 降背光功耗。 */
        }

        state dpmsBlankCollapsed {
            doc /* 熄屏断电态：停止 Video Mode 时序、关 KTZ8868 背光、撤除全部 ICC 带宽票（0 kB/s）、MDSS GDSC 断电。 */
        }

        state suspendS2Idle {
            doc /* 整机休眠态：显示子系统完全断电，LPDDR5X 稳定驻留 LPM 0xd4。 */
        }

        transition highToLowDfps
            first activeHighHz
            accept ContentIdleOrLowFpsEvent
            then dfpsLowHzPorchExtended;

        transition lowDfpsToHigh
            first dfpsLowHzPorchExtended
            accept TouchOrHighFpsBoostEvent
            then activeHighHz;

        transition highToThermal
            first activeHighHz
            accept ThermalGearExceededEvent
            then thermalThrottledHz;

        transition thermalToHigh
            first thermalThrottledHz
            accept ThermalRecoveredEvent
            then activeHighHz;

        transition highToBlank
            first activeHighHz
            accept ScreenBlankEvent
            then dpmsBlankCollapsed;

        transition lowDfpsToBlank
            first dfpsLowHzPorchExtended
            accept ScreenBlankEvent
            then dpmsBlankCollapsed;

        transition blankToHigh
            first dpmsBlankCollapsed
            accept ScreenWakeEvent
            then activeHighHz;

        transition blankToSuspend
            first dpmsBlankCollapsed
            accept SystemSuspendEvent
            then suspendS2Idle;

        transition suspendToBlank
            first suspendS2Idle
            accept SystemResumeEvent
            then dpmsBlankCollapsed;
    }

    /* ==================== 2. Seamless H/V Porch DFPS Action Flow ==================== */

    action def SeamlessHvPorchDfpsFlow {
        doc /* 动作流 1：无闪烁 H/V Porch DFPS 切频（120 -> 60 -> 30 Hz 或 90 -> 50 -> 48 Hz） */

        action arbitrateTargetFps {
            doc /* Step 1: DisplayModeDirector 融合触控空闲与内容帧率，选定目标档位（30/48/50/60/90/120/144 Hz） */
        }
        action dispatchDfpsToSde {
            doc /* Step 2: QTI HWC/SDM 通过 DRM atomic commit 下发新刷新率而不触发完整 modeset 熄屏 */
        }
        action programHvPorchAtVblank {
            doc /* Step 3: sde_encoder_phys_vid 在 VBlank 窗口原子更新 VFP/HFP（如 120Hz VFP=26 -> 60Hz VFP=2684 -> 30Hz VFP=8000），DSI PLL 保持 1.3626 GHz 不断链 */
        }
        action scaleDpuClkAndIccBw {
            doc /* Step 4: sde_core_perf_crtc_update 按新刷新率重算 MDP 时钟、ICC 带宽、UIDLE 与 LLCC 配额，释放 DDR 频点 */
        }

        first start;
        then arbitrateTargetFps;
        then dispatchDfpsToSde;
        then programHvPorchAtVblank;
        then scaleDpuClkAndIccBw;
        then done;
    }

    /* ==================== 3. Zero-Copy UBWC YUV Video Overlay Flow ==================== */

    action def VideoZeroCopyOverlayFlow {
        doc /* 动作流 2：端到端 UBWC YUV -> DPU ViG Overlay 零拷贝视频播放 */

        action decodeUbwcYuvFrame {
            doc /* Step 1: msm_video (Iris VPU) 硬件解码输出 UBWC 压缩 YUV DMA-BUF */
        }
        action assignVigOverlayPlane {
            doc /* Step 2: SurfaceFlinger + HWC/SDM 将 YUV 缓冲直接绑定至 DPU ViG 平面，绕过 GPU 渲染 */
        }
        action matchVideoRefreshRate {
            doc /* Step 3: DisplayModeDirector 将面板 DFPS 切换至视频整数倍帧率（48/50/60/30 Hz）并启用 CABC Video 模式 */
        }
        action directScanoutToPanel {
            doc /* Step 4: DPU ViG 硬件完成 CSC 与缩放，经 DSC 1.2 压缩直出双路 DSI */
        }

        first start;
        then decodeUbwcYuvFrame;
        then assignVigOverlayPlane;
        then matchVideoRefreshRate;
        then directScanoutToPanel;
        then done;
    }

    /* ==================== 4. Thermal Step-Down & CABC Flow ==================== */

    action def ThermalAndCabcFlow {
        doc /* 动作流 3：温控阶梯限刷与 CABC 背光联动 */

        action readThermalLevel {
            doc /* Step 1: Thermal HAL 评估机身温度并映射至 Level 1–10 */
        }
        action lookupFpsCapTable {
            doc /* Step 2: 查询 vendor/etc/display/thermallevel_to_fps.xml（L1-2:144, L3-4:120, L5-7:90, L8-10:60 Hz） */
        }
        action applyFpsCapAndCabc {
            doc /* Step 3: 钳位 DisplayModeDirector 上限，同时经 oplus_display 下发 DSI LP CABC 命令与背光上限 */
        }

        first start;
        then readThermalLevel;
        then lookupFpsCapTable;
        then applyFpsCapAndCabc;
        then done;
    }

    /* ==================== 5. DPMS Blank & Suspend Collapse Flow ==================== */

    action def DpmsBlankCollapseFlow {
        doc /* 动作流 4：熄屏与整机休眠的显示电源彻底关断 */

        action disableBacklightAndPanel {
            doc /* Step 1: 关闭 KTZ8868 背光并发送面板 DSI LP off 命令 */
        }
        action stopVideoTimingAndDsiPhy {
            doc /* Step 2: sde_encoder_phys_vid 停止 Video Mode 时序发生器，关闭双路 DSI PHY/PLL */
        }
        action releaseAllDpuBwAndGdsc {
            doc /* Step 3: sde_core_perf_crtc_release_bw 清零 ICC 带宽票并关闭 MDSS GDSC */
        }
        action enterDdrLpm {
            doc /* Step 4: 整机无其他高票阻塞时 LPDDR5X 进入 200 MHz 或 LPM 0xd4 */
        }

        first start;
        then disableBacklightAndPanel;
        then stopVideoTimingAndDsiPhy;
        then releaseAllDpuBwAndGdsc;
        then enterDdrLpm;
        then done;
    }

    /* ==================== Behavior Instance Container ==================== */

    part displayPowerBehaviorModel {
        state videoPowerSm : VideoModeDisplayPowerStateMachine;
        action seamlessDfps : SeamlessHvPorchDfpsFlow;
        action videoOverlay : VideoZeroCopyOverlayFlow;
        action thermalCabc : ThermalAndCabcFlow;
        action dpmsCollapse : DpmsBlankCollapseFlow;
    }

    /* ==================== Spec42 Views ==================== */

    view powerStatesView : StateTransitionView {
        doc /* Android Video Mode 显示功耗五态闭环状态机图 */
        expose DisplayPowerBehaviorAndStateMachine::VideoModeDisplayPowerStateMachine::**;
    }

    view dfpsFlowView : ActionFlowView {
        doc /* 无缝 H/V Porch DFPS 切频动作流图 */
        expose DisplayPowerBehaviorAndStateMachine::SeamlessHvPorchDfpsFlow::**;
    }

    view videoOverlayFlowView : ActionFlowView {
        doc /* UBWC YUV -> DPU ViG 零拷贝视频动作流图 */
        expose DisplayPowerBehaviorAndStateMachine::VideoZeroCopyOverlayFlow::**;
    }

    view dpmsCollapseFlowView : ActionFlowView {
        doc /* 熄屏与休眠断电动作流图 */
        expose DisplayPowerBehaviorAndStateMachine::DpmsBlankCollapseFlow::**;
    }
}
