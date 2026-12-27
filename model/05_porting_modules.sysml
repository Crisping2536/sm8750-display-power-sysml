package AndroidPortingReferenceModules {
    doc /*
     * Module 5: Porting-Oriented Detailed Subsystem Models (Grounded in Tablet Android Files).
     *
     * 以“向 Ubuntu 主线 Linux (drm/msm + panel-novatek-nt36536 + KWin) 移植”为目标，
     * 对平板 Android 分区实测可读的 4 个核心模块做参数级细化建模（v0.2.1 补充 dtbo_a BLLP/零 DCS 实证及 vendor_boot_a 4-LM/660MHz 拓扑）：
     *   1. XN242_P_D_A0024_vid 7 档 DFPS H/V Porch 时序表（提取自 dtbo_a）
     *   2. SDE Core Perf / DPU12 Quad-Pipe (4-LM) 带宽与时钟模块（提取自 vendor_dlkm_a/msm_drm.ko + vendor_boot_a + DPU12__.xml）
     *   3. 温控阶梯降刷与 CABC/KTZ8868 模块（提取自 vendor/etc/display/thermallevel_to_fps.xml + dtbo_a）
     *   4. OPLUS/QTI 用户态控制面与移植接口契约（提取自 odm/etc/init/hw/init.oplus.display.rc + vendor/etc/perf/）
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== 1. XN242 7-Mode DFPS Timing Table (dtbo_a) ==================== */

    part def DsiVideoTimingMode {
        doc /* 单路 DSI Video Mode 刷新率时序条目（双路横向拼接：totalWidth = perLinkWidth * 2 = 3392） */
        attribute fpsHz : Integer;
        attribute perLinkWidth : Integer = 1696;
        attribute height : Integer = 2400;
        attribute hfp : Integer;
        attribute hbp : Integer;
        attribute hpw : Integer;
        attribute vfp : Integer;
        attribute vbp : Integer;
        attribute vpw : Integer = 2;
        attribute bitclkHz : Integer = 1362553947;
        attribute porchFamily : String;
    }

    part def Xn242DfpsTimingBank {
        doc /* 提取自 dtbo_a qcom,mdss_dsi_panel_XN242_P_D_A0024_vid 的 7 档完整 DFPS 时序与链路参数（零私有 DCS 切频命令） */
        attribute updateMode : String = "dfps_immediate_porch_mode_both_hv_porch";
        attribute displayTopology : String = "4-LM / 4-DSC / 2-INTF (qcom,display-topology = <4 4 2>)";
        attribute dscVersion : String = "1.2 (0x12)";
        attribute dscBpp : Integer = 8;
        attribute dscSliceWidth : Integer = 848;
        attribute dscSliceHeight : Integer = 20;
        attribute cestaHwSleepDisabled : Boolean = true;
        attribute dcsRequiredForDfps : Boolean = false;
        attribute bllpPowerMode : Boolean = true;
        attribute bllpEofPowerMode : Boolean = true;
        attribute trafficMode : String = "non_burst_sync_event";
        attribute txEotAppend : Boolean = true;

        /* Family A: 120 / 60 / 30 Hz — 完全相同的 H-porch (50/64/32) 与 VBP (230)，仅扩展 VFP（vtotal*fps 恒等 318,960） */
        part mode120Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 120;
            attribute :>> hfp = 50;
            attribute :>> hbp = 64;
            attribute :>> hpw = 32;
            attribute :>> vfp = 26;
            attribute :>> vbp = 230;
            attribute :>> porchFamily = "FamilyA_120_60_30_PureVfp";
        }
        part mode60Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 60;
            attribute :>> hfp = 50;
            attribute :>> hbp = 64;
            attribute :>> hpw = 32;
            attribute :>> vfp = 2684;
            attribute :>> vbp = 230;
            attribute :>> porchFamily = "FamilyA_120_60_30_PureVfp";
        }
        part mode30Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 30;
            attribute :>> hfp = 50;
            attribute :>> hbp = 64;
            attribute :>> hpw = 32;
            attribute :>> vfp = 8000;
            attribute :>> vbp = 230;
            attribute :>> porchFamily = "FamilyA_120_60_30_PureVfp";
        }

        /* Family B: 90 / 50 / 48 Hz — 完全相同的 H-porch (210/160/80) 与 VBP (52)，仅扩展 VFP（vtotal*fps 恒等 223,200） */
        part mode90Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 90;
            attribute :>> hfp = 210;
            attribute :>> hbp = 160;
            attribute :>> hpw = 80;
            attribute :>> vfp = 26;
            attribute :>> vbp = 52;
            attribute :>> porchFamily = "FamilyB_90_50_48_PureVfp";
        }
        part mode50Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 50;
            attribute :>> hfp = 210;
            attribute :>> hbp = 160;
            attribute :>> hpw = 80;
            attribute :>> vfp = 2010;
            attribute :>> vbp = 52;
            attribute :>> porchFamily = "FamilyB_90_50_48_PureVfp";
        }
        part mode48Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 48;
            attribute :>> hfp = 210;
            attribute :>> hbp = 160;
            attribute :>> hpw = 80;
            attribute :>> vfp = 2196;
            attribute :>> vbp = 52;
            attribute :>> porchFamily = "FamilyB_90_50_48_PureVfp";
        }

        /* Family C: 144 Hz — 独立紧凑 H/V Porch（4-LM 下仅需 ~318 MHz -> 337 MHz SVS；Linux 2-LM 需 ~635.96 MHz > 575 MHz 被裁） */
        part mode144Hz : DsiVideoTimingMode {
            attribute :>> fpsHz = 144;
            attribute :>> hfp = 34;
            attribute :>> hbp = 20;
            attribute :>> hpw = 16;
            attribute :>> vfp = 26;
            attribute :>> vbp = 52;
            attribute :>> porchFamily = "FamilyC_144_TightPorch";
        }
    }

    /* ==================== 2. SDE Core Perf & DPU12 Quad-Pipe Module ==================== */

    part def SdeCorePerfPortingModule {
        doc /*
         * 提取自 vendor_dlkm_a/lib/modules/msm_drm.ko (sde_core_perf_* 16 符号, sde_power_* 20 符号, sde_cesta_* 32 符号)、
         * vendor_boot_a (qcom,mdss_mdp / qcom,sde_cesta: clock-max-rate = 660 MHz TURBO) 及 vendor/etc/display/DPU12__.xml。
         * 移植关键发现：
         *   1. Android 4-LM Quad-Pipe 使 120/144 Hz 分别仅需 ~284/318 MHz -> 落入 337 MHz SVS 低压档；
         *   2. Video Mode 长 VFP 降刷下必须分离 avg_bw (vdisplay*fps) 与 peak_bw (vtotal*fps)，否则主线 dpu_plane.c 会把 60/30 Hz 锁死在 5.98 GB/s。
         */
        attribute kernelModulePath : String = "vendor_dlkm_a/lib/modules/msm_drm.ko";
        attribute sdeSymbolCount : Integer = 1428;
        attribute vidEncoderSymCount : Integer = 43;
        attribute corePerfSymCount : Integer = 16;
        attribute cestaSymCount : Integer = 32;
        attribute oplusDisplaySymCount : Integer = 193;
        attribute dpuConfigXml : String = "vendor/etc/display/DPU12__.xml";
        attribute quadPipeLmCount : Integer = 4;
        attribute quadPipe120HzCorner : String = "337 MHz (SVS, req ~284 MHz)";
        attribute quadPipe144HzCorner : String = "337 MHz (SVS, req ~318 MHz)";
        attribute mdpMaxClockMHz : Integer = 660;
        attribute avgVsPeakBwSemantic : String = "Separate avg_bw (vdisplay*fps) from peak_bw (vtotal*fps) for VFP-extended Video Mode";
        attribute portingFeasibility : String = "High — P0-a (c55e0efd5068) & P0-b (99dc1281b2d4) verified 6/6 static + 3/3 dynamic 0 underrun; avg_bw down to 1.21 GB/s @ 30Hz (idle power -12%..-35%), exposing secondary non-DPU 1708 MHz DDR floor (dwc3-qcom USB runtime-suspend)";
    }

    /* ==================== 3. Thermal FPS & CABC / Backlight Policy Module ==================== */

    part def ThermalAndCabcPortingModule {
        doc /*
         * 提取自 vendor/etc/display/thermallevel_to_fps.xml 与 dtbo_a KTZ8868/CABC 节点。
         * 移植要点：Linux 侧已有 erhai-thermal 闭环机身温控（/etc/erhai/thermal.conf），
         * 可直接接入刷新率封顶策略（120 -> 90 -> 60 Hz）并通过 panel-novatek-nt36536 暴露 CABC 模式切换。
         */
        attribute thermalMapSource : String = "vendor/etc/display/thermallevel_to_fps.xml";
        attribute level1To2MaxHz : Integer = 144;
        attribute level3To4MaxHz : Integer = 120;
        attribute level5To7MaxHz : Integer = 90;
        attribute level8To10MaxHz : Integer = 60;
        attribute backlightIc : String = "KTZ8868 (min=2, max=2047, inverted-dbv)";
        attribute cabcModes : String = "off, ui, still_image, video (dsi_lp_mode)";
        attribute portingFeasibility : String = "Very High — direct userspace/panel-driver addition";
    }

    /* ==================== 4. Userspace Power/Perf Integration Module ==================== */

    part def UserspacePowerHintPortingModule {
        doc /*
         * 提取自 vendor/etc/powerhint.xml (49.8KB), vendor/etc/perf/perfboostsconfig.xml,
         * vendor/bin/init.kernel.post_boot-sun_default_6_2.sh 与 odm/etc/init/hw/init.oplus.display.rc。
         * 移植要点：在 Linux 上用输入事件驱动的瞬时 CPU boost（替代 erhai-balanced 锁死 1785/1689 MHz 底频），
         * 并配合 KWin/Wayland 刷新率切换与 YUV Overlay 修复。
         */
        attribute postBootScript : String = "vendor/bin/init.kernel.post_boot-sun_default_6_2.sh";
        attribute powerHintXml : String = "vendor/etc/powerhint.xml";
        attribute perfBoostXml : String = "vendor/etc/perf/perfboostsconfig.xml";
        attribute oplusDisplayRc : String = "odm/etc/init/hw/init.oplus.display.rc";
        attribute portingFeasibility : String = "High — decouple CPU idle floor from interactive boost via input-boost daemon";
    }

    /* ==================== 5. P0-b2 Hardware DDR Floor & CESTA Constraint ==================== */

    part def PcieCestaDdrFloorConstraint {
        doc /*
         * 2026-12-27 OPD2413 (erhai / SM8750) P0-b2 实机隔离验证结论：
         *   1. disp_cc_mdss_mdp_clk 改为 clk_branch2_ops 后，息屏 enable_count=0 无异常；
         *      a600000.usb 设为 auto 可正常 suspended (usb-ddr=0/0) 且热插拔恢复正常。
         *   2. 息屏 1708 MHz DDR 底频的唯一主线锁定源为 1c00000.pcie (WCN7850 Wi-Fi)，
         *      其通过 use_pm_opp (dev_pm_opp_set_opp) 投票 1,969,000 kB/s (opp:16000000)。
         *   3. 解绑 Wi-Fi 并将 opp 置 NULL (0) 后，实机 ddr_stats 首次复现 200 MHz (1.16s)、
         *      547 MHz (1.05s) 与 1353 MHz (1.69s) 驻留；但 Wi-Fi 活跃期不可降投（需硬件
         *      ebi_pcie_crm_hw_0 + CESTA 自动切换，否则触发 AER Link Down / PS_HOLD 复位）。
         */
        attribute pcieFloorKbps : Integer = 1969000;
        attribute verifiedSubFloorMhz : String = "200 / 547 / 1353 MHz (isolated Wi-Fi unbound)";
        attribute androidHardwareMechanism : String = "ebi_pcie_crm_hw_0 + CESTA hardware vote switching";
        attribute dailyKernelPolicy : String = "Keep 1969000 kB/s until CRM-HW/CESTA lands; merge disp_cc_mdss_mdp_clk clk_branch2_ops";
    }

    /* ==================== Porting Reference Assembly ==================== */

    part androidPortingReference {
        part xn242Timings : Xn242DfpsTimingBank;
        part sdeCorePerf : SdeCorePerfPortingModule;
        part thermalCabc : ThermalAndCabcPortingModule;
        part userspaceHints : UserspacePowerHintPortingModule;
        part pcieDdrFloor : PcieCestaDdrFloorConstraint;
    }

    /* ==================== Spec42 Views ==================== */

    view portingModulesOverview : GeneralView {
        doc /* 面向 Linux 移植的 Android 四大核心参考模块与参数总览图 */
        expose AndroidPortingReferenceModules::**;
    }
}
