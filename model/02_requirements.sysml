package DisplayPowerRequirements {
    doc /*
     * Module 2: Requirements Hierarchy & Quantitative Constraints (MOP / TPM).
     * Grounded in real OPD2413 Android dtbo_a, vendor_a, odm_a, and vendor_dlkm_a/msm_drm.ko.
     *
     * 需求 ID 与 Linux 伴生模型保持严格 1:1 对齐（R1–R5, SR_PANEL_01..04, SR_POLICY_01..03, SR_DRV_01..04, SR_POWER_01..03）。
     */

    private import ScalarValues::*;
    private import StandardViewDefinitions::*;

    /* ==================== 1. Top-Level System Requirements (R1–R5) ==================== */

    requirement def R1_SeamlessMultiRateVideoDfps {
        doc /* R1：在 DSI Video Mode 无 GRAM 硬件约束下，系统必须支持 7 档（144/120/90/60/50/48/30 Hz）无黑屏 Porch DFPS 动态切频。 */
    }

    requirement def R2_DynamicDpuBandwidthAndClockScaling {
        doc /* R2：刷新率下降或图层减少时，显示驱动必须同步下调 DPU core_clk 与 ICC 内存带宽投票，避免静态/低刷场景长期托底高 DDR 频点。 */
    }

    requirement def R3_ZeroCopyVideoOverlayPath {
        doc /* R3：视频播放必须支持解码器 UBWC YUV 直接送入 DPU ViG Overlay 平面，绕过 GPU YUV->RGB 转换并匹配内容帧率（48/50/60/30 Hz）。 */
    }

    requirement def R4_ClosedLoopThermalAndBacklightControl {
        doc /* R4：系统必须联动温控档位封顶刷新率（144->120->90->60 Hz），并支持外部 KTZ8868 背光与面板 CABC 内容自适应省电。 */
    }

    requirement def R5_CleanBlankAndSuspendPowerCollapse {
        doc /* R5：熄屏或系统休眠时必须彻底停止 DSI Video 扫屏、清零显示 ICC 带宽投票并关闭 MDSS GDSC，允许 LPDDR5X 进入 LPM 0xd4。 */
    }

    /* ==================== 2. Subsystem Requirements ==================== */

    package SR_PANEL_Baseline {
        requirement def SR_PANEL_01_DualDsiVideoModeDsc {
            doc /* SR-PANEL-01：面板 XN242_P_D_A0024_vid 工作在双路 4-lane MIPI-DSI Video Mode，每路 1696x2400（合 3392x2400），DSC 1.2 (8bpp, 848x20 slice)。 */
            attribute totalWidthPx : Integer = 3392;
            attribute perLinkWidthPx : Integer = 1696;
            attribute activeHeightPx : Integer = 2400;
            attribute dsiLinkCount : Integer = 2;
            attribute dsiLanesPerLink : Integer = 4;
            attribute dscBpp : Integer = 8;
            attribute dscSliceWidth : Integer = 848;
            attribute dscSliceHeight : Integer = 20;
            require constraint {
                totalWidthPx == 3392 and perLinkWidthPx == 1696 and activeHeightPx == 2400
                and dsiLinkCount == 2 and dsiLanesPerLink == 4 and dscBpp == 8
            }
        }

        requirement def SR_PANEL_02_ConstantBitclkHvPorchDfps {
            doc /* SR-PANEL-02：面板支持 7 档 DFPS（120/144/90/60/50/48/30 Hz），在恒定 1,362,553,947 Hz bitclk 下通过 H/V Porch 扩展实现无缝切频。 */
            attribute bitclkHz : Integer = 1362553947;
            attribute minRefreshHz : Integer = 30;
            attribute maxRefreshHz : Integer = 144;
            attribute dfpsModeCount : Integer = 7;
            require constraint { minRefreshHz == 30 and maxRefreshHz == 144 and dfpsModeCount == 7 }
        }

        requirement def SR_PANEL_03_ExternalKtz8868Backlight {
            doc /* SR-PANEL-03：背光由外部 KTZ8868 IC 驱动，亮度等级 2–2047，支持 inverted-dbv 与首帧延迟点亮防闪屏。 */
            attribute blMinLevel : Integer = 2;
            attribute blMaxLevel : Integer = 2047;
            require constraint { blMinLevel == 2 and blMaxLevel == 2047 }
        }

        requirement def SR_PANEL_04_CabcContentAdaptiveBacklight {
            doc /* SR-PANEL-04：面板 DDIC 支持在 DSI LP 模式下发 CABC（off/ui/still/video）四档内容自适应背光调制命令。 */
            attribute cabcModesCount : Integer = 4;
            require constraint { cabcModesCount == 4 }
        }
    }

    package SR_POLICY_Baseline {
        requirement def SR_POLICY_01_ContentAndTouchRateArbitration {
            doc /* SR-POLICY-01：DisplayModeDirector + QTI HWC/SDM 融合触控事件、静止计时、视频帧率与应用投票，在 30–144 Hz 间实时仲裁目标刷新率。 */
            attribute minTargetHz : Integer = 30;
            attribute maxTargetHz : Integer = 144;
            require constraint { minTargetHz >= 30 and maxTargetHz <= 144 }
        }

        requirement def SR_POLICY_02_ThermalLevelToFpsCap {
            doc /* SR-POLICY-02：依据 vendor/etc/display/thermallevel_to_fps.xml，按温控等级 1–10 阶梯限制刷新率上限（144->120->90->60 Hz）。 */
            attribute thermalLevelsCount : Integer = 10;
            attribute thermalMinCapHz : Integer = 60;
            require constraint { thermalLevelsCount == 10 and thermalMinCapHz == 60 }
        }

        requirement def SR_POLICY_03_ZeroCopyOverlayRouting {
            doc /* SR-POLICY-03：SurfaceFlinger 与 HWC/SDM 将解码器输出的 UBWC YUV 图层直接分配给 DPU ViG 硬件 Overlay，避免 GPU 合成拷贝。 */
        }
    }

    package SR_DRV_Baseline {
        requirement def SR_DRV_01_ImmediateHvPorchUpdate {
            doc /* SR-DRV-01：sde_encoder_phys_vid 必须在 VBlank 边界原子更新 VFP/HFP 寄存器（dfps_immediate_porch_mode_both_hv_porch），全程不熄屏、不重锁 DSI PLL。 */
        }

        requirement def SR_DRV_02_DynamicCorePerfBwAndClk {
            doc /* SR-DRV-02：sde_core_perf 按当前 DPU12__.xml 硬件预算与实时刷新率/图层动态计算并更新 MDP 时钟、ICC 带宽、UIDLE 与 LLCC 缓存配额。 */
        }

        requirement def SR_DRV_03_CestaHwSleepDisabledGuard {
            doc /* SR-DRV-03：遵循 dtbo_a qcom,mdss-disable-cesta-hw-sleep = true 硬件约束，Video Mode 下不启用会导致欠载的 CESTA 硬件浅睡。 */
            attribute cestaHwSleepDisabled : Boolean = true;
            require constraint { cestaHwSleepDisabled == true }
        }

        requirement def SR_DRV_04_OplusPanelFeatureSysfsBridge {
            doc /* SR-DRV-04：通过 oplus_display 内核扩展暴露背光、CABC、动态 OSC 时钟、ESD 检测与功耗状态接口供用户态协同。 */
        }
    }

    package SR_POWER_Baseline {
        requirement def SR_POWER_01_ScaledIccBwByRefreshRate {
            doc /* SR-POWER-01：ICC/RPMh 按刷新率等比缩放 DPU 带宽投票（120 Hz ~5.98 GB/s -> 60/30 Hz 显著回落），释放 DDR 频点托底。 */
            attribute bw120HzKbps : Integer = 5977055;
            require constraint { bw120HzKbps > 0 }
        }

        requirement def SR_POWER_02_BlankZeroBwAndGdscCollapse {
            doc /* SR-POWER-02：熄屏/DPMS 关闭后，sde_core_perf_crtc_release_bw 必须将显示 ICC 票清零并关闭 MDSS GDSC 电源域。 */
            attribute blankDisplayBwKbps : Integer = 0;
            require constraint { blankDisplayBwKbps == 0 }
        }

        requirement def SR_POWER_03_SuspendDdrLpmResidency {
            doc /* SR-POWER-03：系统休眠态下显示子系统零唤醒干扰，LPDDR5X 正常进入低功耗自刷新（LPM 0xd4）。 */
        }
    }

    /* ==================== Spec42 Views ==================== */

    view requirementsOverview : GeneralView {
        doc /* Android 显示电源顶层需求与四层子系统需求分解图 */
        expose DisplayPowerRequirements::**;
    }
}
