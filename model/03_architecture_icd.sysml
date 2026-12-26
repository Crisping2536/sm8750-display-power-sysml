package DisplayPowerArchitectureAndICD {
    doc /*
     * Module 3: Four-Layer Logical & Physical Architecture, Typed Conjugated Ports (ICD)
     * and Requirement Allocation (satisfy) — Android QTI SDE + OPLUS Stack (OPD2413).
     *
     * 严格对齐四层架构与 5 组共轭端口契约，便于与 sm8750-linux-display-power-sysml 直接逐层对照：
     *   Layer 1 (PanelHardwareLayer)       : XN242_P_D_A0024_vid Video Mode LCD + DSC 1.2 + KTZ8868 + CABC
     *   Layer 2 (UserspacePolicyLayer)     : SurfaceFlinger + DisplayModeDirector + QTI HWC/SDM + OPLUS Thermal/Display
     *   Layer 3 (KernelDisplayDriverLayer) : msm_drm.ko (sde_encoder_phys_vid + sde_core_perf + DPU12 4-LM Quad-Pipe + DualDSI + oplus_display)
     *   Layer 4 (SocPowerInterconnectLayer): ICC/RPMh Voter + LLCC/UIDLE + MDSS GDSC + LPDDR5X Controller
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;
    private import DisplayPowerRequirements::SR_PANEL_Baseline::*;
    private import DisplayPowerRequirements::SR_POLICY_Baseline::*;
    private import DisplayPowerRequirements::SR_DRV_Baseline::*;
    private import DisplayPowerRequirements::SR_POWER_Baseline::*;

    /* ==================== Interface Items (统一接口传递对象) ==================== */

    item def AtomicFrameCommit {
        doc /* 用户态向内核提交的合成帧、UBWC YUV/RGB 图层缓冲与属性更新 */
    }

    item def RefreshRateAndPowerDirective {
        doc /* 目标刷新率（144/120/90/60/50/48/30 Hz）、CABC 档位与熄屏/唤醒指令 */
    }

    item def DsiVideoDscStream {
        doc /* 双路 4-lane MIPI-DSI Video Mode DSC 1.2 压缩像素流与 H/V Porch 同步包 */
    }

    item def DcsLpControlCmd {
        doc /* DSI LP 模式下发给面板 DDIC 的开关屏与 CABC（off/ui/still/video）DCS 命令（DFPS 切频无需 DCS 命令） */
    }

    item def BacklightBrightnessCmd {
        doc /* 发送至外部 KTZ8868 背光 IC 的亮度指令（2–2047, inverted-dbv） */
    }

    item def DpuClockVote {
        doc /* DPU MDP core_clk（4-LM 120/144 Hz 仅需 ~284/318 MHz -> 落入 337 MHz SVS 档，上限 660 MHz TURBO）与 DSI 时钟投票 */
    }

    item def IccBandwidthVote {
        doc /* 向 Interconnect (qnm_mdp -> qnm_mnoc_hf -> llcc_mc -> ebi) 提交的显示带宽投票（分离 avg_bw 与 peak_bw） */
    }

    item def GdscPowerRequest {
        doc /* MDSS/DPU GDSC 电源域开关与 UIDLE/LLCC 状态控制请求 */
    }

    item def DdrOppControlSignal {
        doc /* RPMh 聚合后下发至 LPDDR5X 内存控制器的 OPP 频点或 LPM 0xd4 指令 */
    }

    /* ==================== Typed Ports (5 组对齐共轭端口 ICD) ==================== */

    port def UserspaceToDriverPort {
        doc /* Layer 2 -> Layer 3：帧提交、Overlay 图层与刷新率/CABC/DPMS 指令接口 */
        out item commit : AtomicFrameCommit;
        out item directive : RefreshRateAndPowerDirective;
    }

    port def DsiLinkPort {
        doc /* Layer 3 -> Layer 1：双路 4-lane DSI Video Mode DSC 像素流与 LP DCS 命令接口 */
        out item videoStream : DsiVideoDscStream;
        out item dcsCmd : DcsLpControlCmd;
    }

    port def BacklightControlPort {
        doc /* Layer 3/2 -> Layer 1：外部 KTZ8868 背光亮度控制接口 */
        out item blCmd : BacklightBrightnessCmd;
    }

    port def PowerVotePort {
        doc /* Layer 3 -> Layer 4：DPU 时钟、ICC 带宽与 GDSC 电源域投票接口 */
        out item clkVote : DpuClockVote;
        out item bwVote : IccBandwidthVote;
        out item gdscReq : GdscPowerRequest;
    }

    port def RpmhToDdrPort {
        doc /* Layer 4 内部：RPMh/ICC 聚合器 -> LPDDR5X 内存控制器的频点与 LPM 控制接口 */
        out item ddrOpp : DdrOppControlSignal;
    }

    /* ==================== Layer 2: Android Userspace Policy ==================== */

    part def SurfaceFlingerCompositor {
        doc /* Android 图形合成器：接收 App/Media UBWC YUV 与 UI 图层，驱动 VSync 合成节奏 */
        attribute zeroCopyYuvOverlay : Boolean = true;
    }

    part def DisplayModeDirector {
        doc /* Android 刷新率仲裁器：综合触控事件、视频帧率、空闲计时与应用投票，在 7 档 DFPS 间实时决策 */
        attribute supportedRatesHz : String = "144,120,90,60,50,48,30";
    }

    part def QtiHwcSdm {
        doc /* 高通硬件合成器（HWC / SDM，读 vendor/etc/display/DPU12__.xml）：分配 ViG/DMA 平面并下发无缝 DFPS 与 CABC 指令 */
        port toDriver : UserspaceToDriverPort;
    }

    part def OplusThermalAndPowerPolicy {
        doc /* OPLUS 温控与显示功耗策略（thermallevel_to_fps.xml + odm/etc/custom_power.cfg + powerhint.xml）：按温控等级封顶帧率并协同背光 */
    }

    part def UserspacePolicyLayer {
        doc /* 第 2 层：用户态策略层（SurfaceFlinger + DisplayModeDirector + QTI HWC/SDM + OPLUS Thermal/Power） */
        part compositor : SurfaceFlingerCompositor;
        part rateDirector : DisplayModeDirector;
        part hwcSdm : QtiHwcSdm;
        part thermalPower : OplusThermalAndPowerPolicy;
        port toDriver : UserspaceToDriverPort;
    }

    /* ==================== Layer 3: Qualcomm SDE Kernel Driver ==================== */

    part def SdeEncoderPhysVid {
        doc /* 高通 SDE Video Mode 物理编码器（msm_drm.ko, 43 个符号）：执行 dfps_immediate_porch_mode_both_hv_porch 无缝切频与 VBlank 管理 */
        attribute dfpsMechanism : String = "dfps_immediate_porch_mode_both_hv_porch";
        attribute cestaHwSleepDisabled : Boolean = true;
        port fromUserspace : ~UserspaceToDriverPort;
        port toPower : PowerVotePort;
    }

    part def SdeCorePerfAndDpu12 {
        doc /* DPU 12.0 Quad-Pipe 管线与 sde_core_perf（16 个符号）：4-LM/4-DSC/2-INTF 拓扑使 120/144 Hz 落入 337 MHz SVS 低压档，clock-max-rate=660 MHz (TURBO) */
        attribute dpuHardwareRev : String = "DPU12 (0xc0000000)";
        attribute displayTopology : String = "4-LM / 4-DSC / 2-INTF (qcom,display-topology = <4 4 2>)";
        attribute mdpClk120HzCornerMHz : Integer = 337;
        attribute mdpClk144HzCornerMHz : Integer = 337;
        attribute mdpMaxOppMHz : Integer = 660;
        attribute uidleSupported : Boolean = true;
        attribute llccPerfUpdateSupported : Boolean = true;
    }

    part def DualDsiHostAndPhy {
        doc /* 双路 4-lane MIPI-DSI 控制器与 7nm PHY（phy 0/1, 1.3626 GHz bitclk, LP11 init, BLLP/EOF low-power, non_burst_sync_event, tx-eot-append） */
        attribute dsiBitclkHz : Integer = 1362553947;
        attribute bllpPowerMode : Boolean = true;
        attribute bllpEofPowerMode : Boolean = true;
        port toPanel : DsiLinkPort;
    }

    part def OplusDisplayKernelExt {
        doc /* OPLUS 显示内核扩展（msm_drm.ko 内 193 个 oplus_display_* 符号）：驱动 KTZ8868 背光、CABC、ESD 与 /sys/kernel/oplus_display/* */
        port toBacklight : BacklightControlPort;
    }

    part def KernelDisplayDriverLayer {
        doc /* 第 3 层：内核显示驱动层（vendor_dlkm_a/lib/modules/msm_drm.ko, 6.6.89-android15） */
        part encoderVid : SdeEncoderPhysVid;
        part corePerfDpu : SdeCorePerfAndDpu12;
        part dualDsiPhy : DualDsiHostAndPhy;
        part oplusExt : OplusDisplayKernelExt;
        port fromUserspace : ~UserspaceToDriverPort;
        port toPanel : DsiLinkPort;
        port toBacklight : BacklightControlPort;
        port toPower : PowerVotePort;
    }

    /* ==================== Layer 1: Panel Hardware (Physical Shared Baseline) ==================== */

    part def Xn242VideoModeDdic {
        doc /* CSOT XN242_P_D_A0024_vid 面板驱动 IC（DSI Video Mode, 无片上 GRAM, 3392x2400, DSC 1.2 8bpp, 7 档零 DCS 命令 H/V Porch DFPS 与 4 档 CABC） */
        attribute panelName : String = "XN242 p d dsc video mode panel";
        attribute hasOnChipGram : Boolean = false;
        attribute dcsRequiredForDfps : Boolean = false;
        port fromDsi : ~DsiLinkPort;
    }

    part def Ktz8868BacklightIc {
        doc /* 外部 KTZ8868 背光驱动 IC（2–2047 级, inverted-dbv, delay_until_first_frame） */
        port fromBlCtrl : ~BacklightControlPort;
    }

    part def PanelHardwareLayer {
        doc /* 第 1 层：物理显示面板层（Android 与 Linux 共用同一块硬件面板） */
        part ddic : Xn242VideoModeDdic;
        part backlightIc : Ktz8868BacklightIc;
        port fromDsi : ~DsiLinkPort;
        port fromBlCtrl : ~BacklightControlPort;
    }

    /* ==================== Layer 4: SoC Power & Interconnect ==================== */

    part def IccAndRpmhVoter {
        doc /* Interconnect (qnm_mdp -> qnm_mnoc_hf -> llcc_mc -> ebi) 与 RPMh 硬件投票聚合器 */
        port fromDriver : ~PowerVotePort;
        port toDdr : RpmhToDdrPort;
    }

    part def MdssGdscAndLlccDomain {
        doc /* MDSS/DPU GDSC 电源域与 LLCC 显示切片缓存管理 */
    }

    part def Lpddr5xController {
        doc /* LPDDR5X 内存控制器（200/547/1353/1555/1708/2092/2736/3187/3686/4224/4761 MHz + LPM 0xd4） */
        port fromRpmh : ~RpmhToDdrPort;
    }

    part def SocPowerInterconnectLayer {
        doc /* 第 4 层：SoC 电源与互联投票层（ICC / RPMh / MDSS GDSC / LLCC / LPDDR5X） */
        part iccRpmh : IccAndRpmhVoter;
        part mdssGdscLlcc : MdssGdscAndLlccDomain;
        part ddrCtrl : Lpddr5xController;
        port fromDriver : ~PowerVotePort;
    }

    /* ==================== System Architecture & Connections ==================== */

    part androidDisplayPowerArchitecture {
        part userspacePolicy : UserspacePolicyLayer;
        part kernelDriver : KernelDisplayDriverLayer;
        part panelHw : PanelHardwareLayer;
        part socPower : SocPowerInterconnectLayer;

        /* 顶层四层共轭端口互联（与 Linux 伴生模型拓扑完全一致） */
        connect userspacePolicy.toDriver to kernelDriver.fromUserspace;
        connect kernelDriver.toPanel to panelHw.fromDsi;
        connect kernelDriver.toBacklight to panelHw.fromBlCtrl;
        connect kernelDriver.toPower to socPower.fromDriver;

        /* 内部端口直连 */
        connect socPower.iccRpmh.toDdr to socPower.ddrCtrl.fromRpmh;

        /* ==================== Requirement Allocations (satisfy) ==================== */

        satisfy requirement srPanel01 : SR_PANEL_01_DualDsiVideoModeDsc by panelHw.ddic;
        satisfy requirement srPanel02 : SR_PANEL_02_ConstantBitclkHvPorchDfps by panelHw.ddic;
        satisfy requirement srPanel03 : SR_PANEL_03_ExternalKtz8868Backlight by panelHw.backlightIc;
        satisfy requirement srPanel04 : SR_PANEL_04_CabcContentAdaptiveBacklight by panelHw.ddic;

        satisfy requirement srPolicy01 : SR_POLICY_01_ContentAndTouchRateArbitration by userspacePolicy.rateDirector;
        satisfy requirement srPolicy02 : SR_POLICY_02_ThermalLevelToFpsCap by userspacePolicy.thermalPower;
        satisfy requirement srPolicy03 : SR_POLICY_03_ZeroCopyOverlayRouting by userspacePolicy.compositor;

        satisfy requirement srDrv01 : SR_DRV_01_ImmediateHvPorchUpdate by kernelDriver.encoderVid;
        satisfy requirement srDrv02 : SR_DRV_02_DynamicCorePerfBwAndClk by kernelDriver.corePerfDpu;
        satisfy requirement srDrv03 : SR_DRV_03_CestaHwSleepDisabledGuard by kernelDriver.encoderVid;
        satisfy requirement srDrv04 : SR_DRV_04_OplusPanelFeatureSysfsBridge by kernelDriver.oplusExt;

        satisfy requirement srPower01 : SR_POWER_01_ScaledIccBwByRefreshRate by socPower.iccRpmh;
        satisfy requirement srPower02 : SR_POWER_02_BlankZeroBwAndGdscCollapse by socPower.mdssGdscLlcc;
        satisfy requirement srPower03 : SR_POWER_03_SuspendDdrLpmResidency by socPower.ddrCtrl;
    }

    /* ==================== Spec42 Views ==================== */

    view architectureStructure : GeneralView {
        doc /* Android 四层显示电源架构与需求分配总览图 */
        expose DisplayPowerArchitectureAndICD::**;
    }

    view architectureInterconnection : InterconnectionView {
        doc /* Android 四层共轭端口互联拓扑图 (ICD / IBD) */
        expose DisplayPowerArchitectureAndICD::androidDisplayPowerArchitecture::**;
    }

    view allocationMatrix : GridView {
        doc /* Android 架构组件与子系统需求 satisfy 分配矩阵 */
        expose DisplayPowerArchitectureAndICD::androidDisplayPowerArchitecture::**;
    }
}
