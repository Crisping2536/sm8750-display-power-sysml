package DisplayPowerArchitectureAndICD {
    doc /*
     * Module 3: Four-Layer Logical & Physical Architecture, Typed Conjugated Ports (ICD)
     * and Requirement Allocation (satisfy).
     * INCOSE 5th Ed / ISO 15288: System Architecture Definition.
     *
     * 采用共轭端口 (~PortDef) 保证四层之间的数据、同步、时钟与电源流向严格匹配：
     *   Layer 2 (Android Userspace) -> Layer 3 (Qualcomm SDE Kernel) ->
     *   Layer 1 (Command Mode Panel) & Layer 4 (SoC Power / ICC / RPMh / DDR)。
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;
    private import DisplayPowerRequirements::*;
    private import DisplayPowerRequirements::SR_PANEL_Baseline::*;
    private import DisplayPowerRequirements::SR_POLICY_Baseline::*;
    private import DisplayPowerRequirements::SR_SDE_Baseline::*;
    private import DisplayPowerRequirements::SR_POWER_Baseline::*;

    /* ==================== Interface Items (接口传递对象) ==================== */

    item def AtomicFrameCommit {
        doc /* 用户态向内核提交的合成帧与图层原子更新请求 */
    }

    item def IdleAndRateDirective {
        doc /* HWC/SDM 下发的目标刷新率（DFPS）与空闲进入/退出指令 */
    }

    item def DsiCompressedPacket {
        doc /* 经 VESA DSC 1.2 压缩后的双路 MIPI-DSI 像素数据包 */
    }

    item def DcsRateControlCmd {
        doc /* 在 TE 间隙下发给面板 DDIC 的私有 DCS 动态切频命令 */
    }

    item def DsiUlpsLinkState {
        doc /* MIPI-DSI 物理链路 ULPS（超低功耗态）进出控制信号 */
    }

    item def TeSyncPulse {
        doc /* 面板通过 TE 引脚回报给 SoC 的垂直消隐同步脉冲 */
    }

    item def DpuClockVote {
        doc /* DPU core_clk 与 DSI PHY/PLL 时钟频率投票请求 */
    }

    item def IccBandwidthVote {
        doc /* 向 Interconnect (ICC / RPMh) 提交的显示内存带宽投票（活跃 ~5.5–6.0 GB/s，空闲 0） */
    }

    item def GdscPowerRequest {
        doc /* 通过 pm_runtime 控制的 MDSS/DPU GDSC 电源域开关请求 */
    }

    item def DdrOppControlSignal {
        doc /* RPMh 聚合后下发至 LPDDR5X 内存控制器的 OPP 频点或 LPM 自刷新指令 */
    }

    /* ==================== Typed Ports (接口契约 ICD) ==================== */

    port def HwcToSdePort {
        doc /* 用户态 HWC/SDM -> 内核 SDE 的帧提交与刷新率/空闲指令接口 */
        out item commit : AtomicFrameCommit;
        out item directive : IdleAndRateDirective;
    }

    port def DsiLinkPort {
        doc /* 内核 DSI Host/PHY -> 面板 DDIC 的双路高速像素流、DCS 命令与 ULPS 状态接口 */
        out item pixelPacket : DsiCompressedPacket;
        out item dcsCmd : DcsRateControlCmd;
        out item ulpsState : DsiUlpsLinkState;
    }

    port def TeFeedbackPort {
        doc /* 面板 TE 引脚 -> 内核 SDE 的垂直同步中断接口 */
        out item tePulse : TeSyncPulse;
    }

    port def PowerVotePort {
        doc /* 内核 SDE/DPU -> SoC 电源与互联子系统的时钟、ICC 带宽与 GDSC 断电投票接口 */
        out item clkVote : DpuClockVote;
        out item bwVote : IccBandwidthVote;
        out item gdscReq : GdscPowerRequest;
    }

    port def RpmhToDdrPort {
        doc /* RPMh/ICC 聚合器 -> LPDDR5X 内存控制器的频点与 LPM 控制接口 */
        out item ddrOpp : DdrOppControlSignal;
    }

    /* ==================== Layer 2: Android Userspace Policy ==================== */

    part def SurfaceFlinger {
        doc /* 安卓图形合成器：接收应用图层与视频缓冲并驱动帧提交节奏 */
    }

    part def DisplayModeDirector {
        doc /* 安卓刷新率仲裁器：综合触控状态、视频帧率（24/30/60fps）与应用投票决策目标 Hz */
    }

    part def QtiHwcSdm {
        doc /* 高通硬件合成器（HWC / SDM）：执行 Idle Timer 空闲判定、单层合并与无闪烁 DFPS 指令下发 */
        port toSde : HwcToSdePort;
    }

    part def AndroidUserspacePolicySubsystem {
        doc /* 第 2 层：用户态策略层（SurfaceFlinger + DisplayModeDirector + QTI HWC/SDM） */
        part surfaceFlinger : SurfaceFlinger;
        part modeDirector : DisplayModeDirector;
        part hwcSdm : QtiHwcSdm;
        port toSde : HwcToSdePort;
    }

    /* ==================== Layer 3: Qualcomm SDE Kernel Subsystem ==================== */

    part def SdeEncoderPhysCmd {
        doc /* 高通下游 Command Mode 物理编码器：核心 idle_pc 状态机、TE Kickoff 门控与快速唤醒调度 */
        port fromHwc : ~HwcToSdePort;
        port fromTe : ~TeFeedbackPort;
        port toPower : PowerVotePort;
    }

    part def DpuCorePipeline {
        doc /* DPU 硬件合成与扫描管线（SSPP/LM/DSC 1.2 编码器，120 Hz 时 core_clk ~1.136 GHz / bw ~5.5–6.0 GB/s） */
    }

    part def DualDsiHostAndPhy {
        doc /* 双路 MIPI-DSI 主机控制器与 7nm PHY/PLL：执行像素推送、DCS 切频发包与 ULPS 进出 */
        port toPanel : DsiLinkPort;
    }

    part def QualcommSdeKernelSubsystem {
        doc /* 第 3 层：内核显示驱动层（sde_encoder_phys_cmd + DPU + Dual-DSI Host/PHY） */
        part encoderPhysCmd : SdeEncoderPhysCmd;
        part dpuCore : DpuCorePipeline;
        part dualDsiPhy : DualDsiHostAndPhy;
        port fromHwc : ~HwcToSdePort;
        port fromTe : ~TeFeedbackPort;
        port toPanel : DsiLinkPort;
        port toPower : PowerVotePort;
    }

    /* ==================== Layer 1: Command Mode Panel Hardware ==================== */

    part def PanelDdicController {
        doc /* 面板驱动 IC（如 Novatek NT36536 / CSOT XN242）：解码 DSC 1.2 并响应 DCS 动态切频命令 */
        port fromDsi : ~DsiLinkPort;
    }

    part def PanelOnChipGram {
        doc /* 面板片上帧缓存（GRAM）：在 SoC 停止 Kickoff 后自主维持 3392x2400 静态画面刷新 */
    }

    part def PanelTeGenerator {
        doc /* 面板 TE 同步脉冲发生器：通过硬件引脚向 SoC 报告垂直消隐窗口 */
        port toSde : TeFeedbackPort;
    }

    part def CommandModePanelSubsystem {
        doc /* 第 1 层：硬件面板层（MIPI-DSI Command Mode + 片上 GRAM + TE 同步引脚） */
        part ddic : PanelDdicController;
        part gram : PanelOnChipGram;
        part teGen : PanelTeGenerator;
        port fromDsi : ~DsiLinkPort;
        port toSde : TeFeedbackPort;
    }

    /* ==================== Layer 4: SoC Power & Interconnect ==================== */

    part def IccAndRpmhVoter {
        doc /* Interconnect (ICC) 与 RPMh 硬件投票聚合器：汇总 DPU/CPU/GPU/外设带宽票并驱动 DDR 调频 */
        port fromSde : ~PowerVotePort;
        port toDdr : RpmhToDdrPort;
    }

    part def MdssGdscPowerDomain {
        doc /* MDSS / DPU 硬件电源域（GDSC）：在 pm_runtime_put 后彻底断电消除静态漏电 */
    }

    part def Lpddr5xController {
        doc /* LPDDR5X 内存控制器：在显示高带宽票撤除后从 1708 MHz 降至 200/547 MHz 或进入 LPM */
        port fromRpmh : ~RpmhToDdrPort;
    }

    part def SocPowerInterconnectSubsystem {
        doc /* 第 4 层：SoC 电源与总线投票层（ICC / RPMh / MDSS GDSC / LPDDR5X） */
        part iccRpmh : IccAndRpmhVoter;
        part mdssGdsc : MdssGdscPowerDomain;
        part ddrCtrl : Lpddr5xController;
        port fromSde : ~PowerVotePort;
    }

    /* ==================== System Architecture & Connections ==================== */

    part displayPowerArchitecture {
        part userspacePolicy : AndroidUserspacePolicySubsystem;
        part sdeKernel : QualcommSdeKernelSubsystem;
        part cmdPanel : CommandModePanelSubsystem;
        part socPower : SocPowerInterconnectSubsystem;

        /* 顶层四层互联（严格匹配共轭端口） */
        connect userspacePolicy.toSde to sdeKernel.fromHwc;
        connect sdeKernel.toPanel to cmdPanel.fromDsi;
        connect cmdPanel.toSde to sdeKernel.fromTe;
        connect sdeKernel.toPower to socPower.fromSde;

        /* 内部端口直连 */
        connect socPower.iccRpmh.toDdr to socPower.ddrCtrl.fromRpmh;

        /* ==================== Requirement Allocations (satisfy) ==================== */

        satisfy requirement srPanel01 : SR_PANEL_01_CommandModeGramRetention by cmdPanel.gram;
        satisfy requirement srPanel02 : SR_PANEL_02_TeSyncFeedback by cmdPanel.teGen;
        satisfy requirement srPanel03 : SR_PANEL_03_DcsSeamlessRateSwitch by cmdPanel.ddic;

        satisfy requirement srPolicy01 : SR_POLICY_01_ContentAwareRateVoting by userspacePolicy.modeDirector;
        satisfy requirement srPolicy02 : SR_POLICY_02_IdleTimerDetection by userspacePolicy.hwcSdm;

        satisfy requirement srSde01 : SR_SDE_01_StopTeKickoffOnIdle by sdeKernel.encoderPhysCmd;
        satisfy requirement srSde02 : SR_SDE_02_DsiUlpsAndPhyGate by sdeKernel.dualDsiPhy;
        satisfy requirement srSde03 : SR_SDE_03_FastAtomicWakeRestore by sdeKernel.encoderPhysCmd;

        satisfy requirement srPower01 : SR_POWER_01_ZeroIccVoteOnIdle by socPower.iccRpmh;
        satisfy requirement srPower02 : SR_POWER_02_MdssGdscPowerCollapse by socPower.mdssGdsc;
        satisfy requirement srPower03 : SR_POWER_03_DdrLowFreqRelease by socPower.ddrCtrl;
    }

    /* ==================== Spec42 Views ==================== */

    view architectureStructure : GeneralView {
        doc /* 四层显示功耗系统结构分解与需求分配总览图 */
        expose DisplayPowerArchitectureAndICD::**;
    }

    view architectureInterconnection : InterconnectionView {
        doc /* 四层共轭端口互联拓扑与接口契约图 (ICD / IBD) */
        expose DisplayPowerArchitectureAndICD::displayPowerArchitecture::**;
    }

    view allocationMatrix : GridView {
        doc /* 架构组件与子系统需求 satisfy 分配矩阵 */
        expose DisplayPowerArchitectureAndICD::displayPowerArchitecture::**;
    }
}
