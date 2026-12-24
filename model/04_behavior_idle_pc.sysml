package DisplayPowerBehaviorAndStateMachine {
    doc /*
     * Module 4: Dynamic Behavior — idle_pc State Machine & Causal Action Flows.
     * INCOSE 5th Ed / ISO 15288: Behavioral Modeling (State Transition & Activity Flows).
     *
     * 精确刻画安卓 SM8750 Command Mode 显示子系统的三个核心动态行为：
     *   1. idle_pc 五态闭环状态机（ActiveScanout <-> PanelSelfRefreshCollapsed）。
     *   2. 进入休眠（Idle Collapse）六步因果链：停 TE Kickoff -> GRAM 自刷新 -> DSI ULPS -> 撤 ICC 票 -> GDSC 断电 -> DDR 降频。
     *   3. 瞬时唤醒（Wake Restore）与无缝动态切频（Seamless DFPS）动作流。
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== Trigger Events / Signals ==================== */

    attribute def IdleTimerExpiredEvent {
        doc /* 屏幕画面静止超过 Idle Timer 阈值（70–1000 ms） */
    }

    attribute def IdleCollapseCompletedEvent {
        doc /* DSI ULPS、ICC 带宽清零与 MDSS GDSC 断电全部完成 */
    }

    attribute def TouchOrCommitArrivedEvent {
        doc /* 用户触控屏幕或 SurfaceFlinger 提交新帧（atomic commit） */
    }

    attribute def WakeFirstFrameDoneEvent {
        doc /* MDSS 恢复供电、退出 ULPS 并在下一个 TE 脉冲完成首帧 Kickoff */
    }

    /* ==================== 1. idle_pc State Machine ==================== */

    state def IdlePowerCollapseStateMachine {
        doc /* 高通 SDE (sde_encoder_phys_cmd) Idle Power Collapse 五态闭环状态机 */

        entry; then activeScanout;

        state activeScanout {
            doc /* 活跃扫描态：按当前 DFPS 刷新率在 TE 脉冲向面板 GRAM 推帧，DPU 持有 core_clk 与 ~5.5–6.0 GB/s ICC 带宽票，DDR >= 1708 MHz。 */
        }

        state idleTimerPending {
            doc /* 空闲计时态：无新图层提交，HWC 启动 Idle Timer 并准备将多图层合并为单层。 */
        }

        state enteringIdlePc {
            doc /* 进入休眠态：停止 TE Kickoff -> 面板切入 GRAM 自刷新 -> DSI 进 ULPS 关 PHY/PLL -> 撤 core_clk 与 ICC 票 -> MDSS GDSC 断电。 */
        }

        state panelSelfRefreshCollapsed {
            doc /* 深度自刷新断电态（idle_pc）：MDSS/DPU 断电、DSI 处于 ULPS、显示 ICC 票为 0、LPDDR5X 回落至 200/547 MHz 或 LPM，面板靠 GRAM 维持画面。 */
        }

        state wakingFromIdlePc {
            doc /* 瞬时唤醒态（< 8.33 ms）：MDSS GDSC 重新上电 -> 拉起时钟与 ICC 带宽票 -> DSI 退出 ULPS -> 对齐下一个 TE 脉冲发送首帧。 */
        }

        transition activeToPending
            first activeScanout
            accept IdleTimerExpiredEvent
            then idleTimerPending;

        transition pendingCancelledByCommit
            first idleTimerPending
            accept TouchOrCommitArrivedEvent
            then activeScanout;

        transition pendingToEntering
            first idleTimerPending
            accept IdleTimerExpiredEvent
            then enteringIdlePc;

        transition enteringToCollapsed
            first enteringIdlePc
            accept IdleCollapseCompletedEvent
            then panelSelfRefreshCollapsed;

        transition collapsedToWaking
            first panelSelfRefreshCollapsed
            accept TouchOrCommitArrivedEvent
            then wakingFromIdlePc;

        transition wakingToActive
            first wakingFromIdlePc
            accept WakeFirstFrameDoneEvent
            then activeScanout;
    }

    /* ==================== 2. Idle Collapse Action Flow ==================== */

    action def IdleCollapseSequence {
        doc /* 进入休眠（Idle 路径）端到端动作流：从静止判定到 DDR 释放 */

        action detectStaticFrame {
            doc /* Step 1: HWC/SDM 检测到无新帧提交超过阈值，合并单层并通知内核空闲 */
        }
        action stopTeKickoff {
            doc /* Step 2: sde_encoder_phys_cmd 停止响应 TE 脉冲发起帧传输，面板由片上 GRAM 接管自刷新 */
        }
        action enterDsiUlpsAndGatePhy {
            doc /* Step 3: 双路 MIPI-DSI 切入 ULPS 超低功耗态并关闭 DSI PHY/PLL */
        }
        action releaseDpuClkAndIccVote {
            doc /* Step 4: 撤销 DPU core_clk 请求并将向 RPMh/ICC 申请的显示带宽投票清零 */
        }
        action collapseMdssGdsc {
            doc /* Step 5: 通过 pm_runtime_put 关闭 MDSS/DPU GDSC 电源域 */
        }
        action releaseDdrFrequency {
            doc /* Step 6: LPDDR5X 摆脱 1708 MHz 带宽托底，回落至 200/547 MHz 或进入 LPM 自刷新 */
        }

        first start;
        then detectStaticFrame;
        then stopTeKickoff;
        then enterDsiUlpsAndGatePhy;
        then releaseDpuClkAndIccVote;
        then collapseMdssGdsc;
        then releaseDdrFrequency;
        then done;
    }

    /* ==================== 3. Instant Wake Action Flow ==================== */

    action def WakeRestoreSequence {
        doc /* 瞬时唤醒（Wake 路径）动作流：单帧周期内无感恢复显示 */

        action receiveWakeEvent {
            doc /* Step 1: 捕获触控中断或 SurfaceFlinger 新帧 atomic commit */
        }
        action powerOnMdssGdsc {
            doc /* Step 2: pm_runtime_get 重新为 MDSS/DPU GDSC 上电 */
        }
        action restoreClkAndIccVote {
            doc /* Step 3: 恢复 DPU core_clk 与满足当前刷新率所需的 ICC 内存带宽投票 */
        }
        action exitDsiUlps {
            doc /* Step 4: 重启 DSI PHY/PLL 并控制双路 MIPI-DSI 退出 ULPS */
        }
        action alignTeAndKickoffFrame {
            doc /* Step 5: 对齐下一个面板 TE 同步脉冲，将新帧压入面板 GRAM 完成无撕裂输出 */
        }

        first start;
        then receiveWakeEvent;
        then powerOnMdssGdsc;
        then restoreClkAndIccVote;
        then exitDsiUlps;
        then alignTeAndKickoffFrame;
        then done;
    }

    /* ==================== 4. Seamless DFPS / VRR Action Flow ==================== */

    action def SeamlessDfpsSwitchSequence {
        doc /* 动态降刷（DFPS / VRR）无闪烁切频动作流 */

        action evaluateContentAndTouch {
            doc /* Step 1: DisplayModeDirector 结合触控状态、视频帧率（24/30/60fps）与应用投票决策目标刷新率 */
        }
        action dispatchDfpsToHwc {
            doc /* Step 2: 通过 HWC/SDM 向内核 SDE 下发无闪烁切频指令（不触发完整 modeset 黑屏） */
        }
        action sendDcsInTeWindow {
            doc /* Step 3: 驱动在 TE 消隐间隙通过 DSI 下发私有 DCS 命令修改面板 DDIC 内部刷新周期 */
        }
        action updateDpuAndIccBudget {
            doc /* Step 4: 按新刷新率档位同步调整 DPU core_clk 与显示带宽预算 */
        }

        first start;
        then evaluateContentAndTouch;
        then dispatchDfpsToHwc;
        then sendDcsInTeWindow;
        then updateDpuAndIccBudget;
        then done;
    }

    /* ==================== Behavior Instance Container ==================== */

    part displayPowerBehaviorModel {
        state idlePcSm : IdlePowerCollapseStateMachine;
        action idleCollapse : IdleCollapseSequence;
        action wakeRestore : WakeRestoreSequence;
        action seamlessDfps : SeamlessDfpsSwitchSequence;
    }

    /* ==================== Spec42 Views ==================== */

    view idlePcStatesView : StateTransitionView {
        doc /* idle_pc 空闲断电五态闭环状态机图 */
        expose DisplayPowerBehaviorAndStateMachine::IdlePowerCollapseStateMachine::**;
    }

    view idleCollapseFlowView : ActionFlowView {
        doc /* 进入休眠（Idle 路径）六步因果动作流图 */
        expose DisplayPowerBehaviorAndStateMachine::IdleCollapseSequence::**;
    }

    view wakeRestoreFlowView : ActionFlowView {
        doc /* 瞬时唤醒（Wake 路径）动作流图 */
        expose DisplayPowerBehaviorAndStateMachine::WakeRestoreSequence::**;
    }

    view dfpsSwitchFlowView : ActionFlowView {
        doc /* 动态降刷（DFPS / VRR）无闪烁切频动作流图 */
        expose DisplayPowerBehaviorAndStateMachine::SeamlessDfpsSwitchSequence::**;
    }
}
