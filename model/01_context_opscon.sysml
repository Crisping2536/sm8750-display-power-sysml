package DisplayPowerContextAndOpsCon {
    doc /*
     * Module 1: System Context, Boundary (SoI vs External Systems), Stakeholders & OpsCon.
     * INCOSE 5th Ed / ISO 15288: Business or Mission Analysis & Stakeholder Needs.
     *
     * 目标系统 (System-of-Interest, SoI):
     *   AndroidDisplayPowerSystem — 覆盖高通 SM8750 安卓平台从用户态合成器
     *   (SurfaceFlinger / DisplayModeDirector / QTI HWC-SDM)、内核显示驱动
     *   (SDE sde_encoder_phys_cmd / DPU / Dual-DSI PHY)、SoC 电源与互联投票
     *   (ICC / RPMh / MDSS GDSC) 到 MIPI-DSI Command Mode 面板 (DDIC + GRAM + TE)
     *   的完整低功耗显示闭环。
     *
     * 外部系统 (External Systems):
     *   Android 应用/视频渲染管线、触控输入子系统、LPDDR5X 内存子系统、
     *   整机电池与 PMIC 供电轨。
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== Stakeholders (利益相关者) ==================== */

    part def EndUser {
        doc /* 终端用户：期望亮屏阅读与观影续航持久，且触控滑动与切频全程顺滑无黑屏闪烁。 */
    }

    part def SystemPowerArchitect {
        doc /* 系统功耗架构师：追求静态亮屏下彻底撤除 DPU 对 DDR 的高带宽投票，消除 1708 MHz 锁频底噪。 */
    }

    part def DisplayDriverEngineer {
        doc /* 显示驱动工程师：维护面板 DCS 时序、TE 同步、DSC 1.2 压缩与 idle_pc 状态机稳定性。 */
    }

    /* ==================== External Systems (外部系统) ==================== */

    part def AndroidAppMediaPipeline {
        doc /* 外部应用与媒体渲染管线：向 SurfaceFlinger 提交 UI 图层、24/30/60fps 视频帧与刷新率投票。 */
    }

    part def TouchInputSubsystem {
        doc /* 外部触控输入子系统（如 Novatek NT36536 触控层）：产生触控事件触发即时升刷与 idle_pc 唤醒。 */
    }

    part def Lpddr5xMemorySubsystem {
        doc /* 外部 LPDDR5X 内存子系统：按 RPMh/ICC 聚合带宽投票在 200/547/1353/1555/1708..4761 MHz 间切换或进入 LPM。 */
    }

    part def PmicPowerRailSubsystem {
        doc /* 外部 PMIC 供电与电池系统：为 MDSS/DPU GDSC、DSI PHY 与面板背光/偏压供电。 */
    }

    /* ==================== System-of-Interest (目标系统黑盒) ==================== */

    part def AndroidDisplayPowerSystem {
        doc /* 目标系统 (SoI)：SM8750 安卓 Command Mode 自刷新、动态降刷与空闲断电闭环系统。 */
    }

    /* ==================== Operational Scenarios (典型运行场景 OpsCon) ==================== */

    use case def StaticScreenIdleCollapse {
        doc /*
         * 场景 1（静态画面空闲断电）：
         * 桌面或文档画面静止超过 Idle Timer 阈值 -> HWC 合并单层并通知空闲 ->
         * SDE 停止 TE Kickoff，面板由片上 GRAM 自刷新 -> DSI 进入 ULPS ->
         * 撤销 DPU core_clk 与 ICC 带宽投票 -> MDSS GDSC 断电 -> DDR 回落至 200/547 MHz 或 LPM。
         */
    }

    use case def ContentDrivenDfpsScaling {
        doc /*
         * 场景 2（内容驱动动态降刷 DFPS/VRR）：
         * 播放 24/30/60fps 视频或轻载阅读时，DisplayModeDirector 结合应用投票与触控空闲状态，
         * 通过 HWC/SDE 在 TE 间隙下发面板 DCS 命令无闪烁切换 DDIC 刷新率（144/120/90/60/50/48/30 Hz）。
         */
    }

    use case def TouchTriggeredInstantWake {
        doc /*
         * 场景 3（触控瞬时唤醒）：
         * 处于 idle_pc 断电态时用户触碰屏幕或有新帧提交 -> 内核在 atomic commit 前唤醒 MDSS GDSC、
         * 恢复 DPU/DSI 时钟与 ICC 带宽投票、退出 DSI ULPS -> 对齐下一个 TE 脉冲完成首帧 Kickoff（< 1 帧周期）。
         */
    }

    /* ==================== System Context Assembly ==================== */

    part displayPowerContext {
        part endUser : EndUser;
        part powerArchitect : SystemPowerArchitect;
        part driverEngineer : DisplayDriverEngineer;

        part appPipeline : AndroidAppMediaPipeline;
        part touchInput : TouchInputSubsystem;
        part lpddr5x : Lpddr5xMemorySubsystem;
        part pmicRails : PmicPowerRailSubsystem;

        part soi : AndroidDisplayPowerSystem;

        use case staticIdle : StaticScreenIdleCollapse;
        use case dynamicDfps : ContentDrivenDfpsScaling;
        use case instantWake : TouchTriggeredInstantWake;
    }

    /* ==================== Spec42 Views ==================== */

    view contextOverview : GeneralView {
        doc /* 系统上下文边界、利益相关者与运行场景总览图 */
        expose DisplayPowerContextAndOpsCon::**;
    }
}
