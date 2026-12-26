package DisplayPowerContextAndOpsCon {
    doc /*
     * Module 1: System Context, Boundary (SoI vs External Systems), Stakeholders & OpsCon.
     * Target Hardware: OnePlus Pad 2 Pro (OPD2413) — Qualcomm SM8750 (Snapdragon 8 Elite)
     *                  + CSOT XN242_P_D_A0024_vid (3392x2400 Dual-DSI Video Mode LCD + DSC 1.2)
     *                  + Novatek NT36536 Touch + KTZ8868 External Backlight IC.
     *
     * v0.2.0 硬件实测纠偏（基于平板 dtbo_a / super vendor_a / odm_a / vendor_dlkm_a 只读提取）：
     *   原 v0.1.0 曾假设面板为 DSI Command Mode + 片上 GRAM + TE + idle_pc。
     *   实测证实 OPD2413 面板为无 GRAM 的 DSI Video Mode LCD（qcom,mdss-dsi-panel-type = dsi_video_mode），
     *   且 dtbo_a 显式设置 qcom,mdss-disable-cesta-hw-sleep = true。
     *   Android (ColorOS 16 / QTI SDE) 真正的显示功耗闭环核心为：
     *     1. 7 档无缝 H/V Porch DFPS 动态刷新率切换（144/120/90/60/50/48/30 Hz，恒定 1.3626 GHz bitclk）；
     *     2. SDE Core Perf 动态带宽/时钟投票 + UIDLE/LLCC 优化；
     *     3. 热管理阶梯降刷（thermallevel_to_fps.xml）+ 面板 CABC 动态背光调制；
     *     4. 端到端 UBWC YUV -> DPU ViG Overlay 零拷贝视频通路。
     *
     * 本模型与 Linux 侧伴生仓库 sm8750-linux-display-power-sysml 保持严格 1:1 四层同构，用于跨系统移植对照。
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== Stakeholders (利益相关者) ==================== */

    part def EndUser {
        doc /* 终端用户：期望亮屏阅读与观影续航持久，触控滑动、视频播放与刷新率切换全程无闪烁。 */
    }

    part def SystemPowerArchitect {
        doc /* 系统功耗架构师：通过动态降刷、DPU 带宽收敛与零拷贝视频管线降低亮屏平台功耗与 DDR 频点托底。 */
    }

    part def DisplayPortingEngineer {
        doc /* 显示驱动移植工程师：从 Android dtbo_a / msm_drm.ko (SDE) / vendor_a / odm_a 提取可移植机制，迁移至主线 Linux drm/msm。 */
    }

    /* ==================== External Systems (外部系统) ==================== */

    part def AppAndMediaPipeline {
        doc /* 外部应用与媒体渲染管线：向 SurfaceFlinger 提交 UI 图层、qcom-iris/msm_video UBWC YUV 视频帧与帧率投票。 */
    }

    part def TouchInputSubsystem {
        doc /* 外部触控输入子系统（Novatek NT36536）：产生触控中断触发 DisplayModeDirector / Perf HAL 瞬时升刷与 CPU boost。 */
    }

    part def Lpddr5xMemorySubsystem {
        doc /* 外部 LPDDR5X 内存子系统：按 RPMh/ICC 聚合带宽投票在 200/547/1353/1555/1708..4761 MHz 间切换，熄屏/s2idle 时入 LPM 0xd4。 */
    }

    part def PmicAndThermalSubsystem {
        doc /* 外部 PMIC 供电与整机热管理子系统：为 MDSS GDSC、DSI PHY、KTZ8868 背光供电，并输出温控档位（Level 1–10）。 */
    }

    /* ==================== System-of-Interest (目标系统黑盒) ==================== */

    part def AndroidDisplayPowerSystem {
        doc /* 目标系统 (SoI)：SM8750 Android (ColorOS 16 / QTI SDE 6.6.89) Video Mode 显示电源管理系统。 */
        attribute osStack : String = "Android 15 / ColorOS 16 (Kernel 6.6.89-android15)";
        attribute panelMode : String = "dsi_video_mode";
        attribute supportedRatesCount : Integer = 7;
        attribute seamlessDfpsSupported : Boolean = true;
        attribute hwPsrSupported : Boolean = false;
    }

    /* ==================== Operational Scenarios (典型运行场景 OpsCon) ==================== */

    use case def ActiveHighRefreshInteraction {
        doc /*
         * 场景 1（高刷交互态）：
         * 用户触控或滚动界面 -> DisplayModeDirector 升至 120/144 Hz -> DPU12 全速扫描，
         * SDE Core Perf 按当前帧率与图层数投票 MDP 时钟与 ICC 带宽（~5.5–6.0 GB/s）。
         */
    }

    use case def ContentDrivenSeamlessDfps {
        doc /*
         * 场景 2（内容与空闲驱动的无缝 Porch DFPS 降刷）：
         * 静态阅读或播放 24/30/48/50/60fps 视频时，DisplayModeDirector 与 QTI HWC/SDM 决策降刷 ->
         * sde_encoder_phys_vid 在 VBlank 窗口以 dfps_immediate_porch_mode_both_hv_porch 调整 VFP/HFP
         * （如 120Hz VFP=26 -> 60Hz VFP=2684 -> 30Hz VFP=8000，无需重锁 1.3626 GHz DSI bitclk）->
         * 同步下调 DPU 核心时钟与 ICC 带宽投票，降低 DDR 托底频点。
         */
    }

    use case def ThermalAndCabcPowerCapping {
        doc /*
         * 场景 3（温控阶梯降刷与 CABC 背光节能）：
         * 机身温度升高 -> Thermal HAL 查 vendor/etc/display/thermallevel_to_fps.xml（Level 1–10 对应 144->120->90->60 Hz）
         * 限制上限帧率；同时按场景切换面板 CABC（off/ui/still/video）与 KTZ8868 背光曲线降耗。
         */
    }

    use case def ScreenOffAndSuspendCollapse {
        doc /*
         * 场景 4（熄屏与整机休眠断电）：
         * 熄屏/待机 -> 停止 Video Mode 时序发生器 -> 关闭 KTZ8868 背光 -> DSI 进 LP11/关闭 PHY ->
         * sde_core_perf_crtc_release_bw 撤除全部 ICC 带宽票 -> MDSS GDSC 断电 -> DDR 进入 LPM 0xd4。
         */
    }

    /* ==================== System Context Assembly ==================== */

    part displayPowerContext {
        part endUser : EndUser;
        part powerArchitect : SystemPowerArchitect;
        part portingEngineer : DisplayPortingEngineer;

        part appPipeline : AppAndMediaPipeline;
        part touchInput : TouchInputSubsystem;
        part lpddr5x : Lpddr5xMemorySubsystem;
        part pmicThermal : PmicAndThermalSubsystem;

        part soi : AndroidDisplayPowerSystem;

        use case highHzInteract : ActiveHighRefreshInteraction;
        use case seamlessDfps : ContentDrivenSeamlessDfps;
        use case thermalCabc : ThermalAndCabcPowerCapping;
        use case screenOffCollapse : ScreenOffAndSuspendCollapse;
    }

    /* ==================== Spec42 Views ==================== */

    view contextOverview : GeneralView {
        doc /* Android SM8750 Video Mode 显示电源系统上下文边界与四类运行场景总览图 */
        expose DisplayPowerContextAndOpsCon::**;
    }
}
