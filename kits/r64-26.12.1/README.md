# R6.4 + 26.12.1

[Install and roll back](../../RELEASE_NOTES.26121.md) · [中文实测说明](#实测说明)

This hybrid uses the Boot Camp 30.0.13045.22003 kernel and Display2 B026884. DirectX 12, DirectX 11, Vulkan and OpenGL code sections changed since 26.11.2. The kernel and the FSR provider code matched the previous build. AMD Software opened after a normal reboot, and Black Myth: Wukong loaded the new DirectX files. The existing local FSR 4.1.2 setup initialized at both output sizes. No game files ship in this kit.

## One-machine baseline

MacBookPro16,4, i9-9980HK, Radeon Pro 5600M, Windows Balanced, on AC. Render scale 67%, in-game frame generation and frame limit disabled. Representative late foreground samples follow. PresentMon 2.6.1 supplied displayed frame intervals. ADLX supplied median GPU clock and power.

| Output | Driver | Duration | Displayed FPS | P99 frame interval | GPU MHz | GPU W |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 3072×1728 | 26.11.2 | 39.71 s | 16.27 | 65.70 ms | 561 | 30 |
| 3072×1728 | 26.12.1 | 58.90 s | 19.57 | 57.98 ms | 596 | 31 |
| 1600×900 | 26.11.2 | 31.90 s | 34.77 | 32.46 ms | 573 | 26 |
| 1600×900 | 26.12.1 | 59.24 s | 40.70 | 30.52 ms | 728 | 28.5 |

The 26.11.2 samples followed short CPU limit experiments with the original plan restored. The battery was charging at roughly 20–23 W in those samples and 0 W in the 26.12.1 samples. Camera, movement, temperature history and duration differed. These results cannot establish a driver speedup or rank reliability.

Across the 26.12.1 capture, the clock analysis retained 402.55 seconds after minute 10. The median was 609 MHz at 3K and 739 MHz at 900p. No retained late interval started above 1000 MHz. Windows recorded [processor power event 37](https://learn.microsoft.com/en-us/troubleshoot/windows-server/deployment/event-id-37-windows-kernel-processor-power). That establishes a CPU constraint. The exact GPU constraint is unknown. PresentMon predominantly showed independent flip, with no confirmed hardware overlay allocation.

## Repeat the measurement

1. Use the same AC adapter, battery charge state, cooling conditions, camera and output dimensions for each run. Let shaders finish compiling first. Keep firmware and safety controls enabled.
2. Open a save, run `TEST-WUKONG-CLOCKS.cmd` as administrator and return to the game within eight seconds. Stay in the scene for 16 minutes. The script stops if external power is lost. It changes no power, fan or game settings.
3. Read `State/Clocks-*/clocks.json`. The second result skips 600 seconds. Valid intervals have foreground and AC at both endpoints, matching window dimensions, valid clock readings and a gap of at most 2.5 s. Each interval uses the first sample's clock, weighted by elapsed time. Busy intervals start at 90% GPU utilization or higher. Null means insufficient data. Menus and movement cannot be detected automatically.
4. Separately use `TEST-WUKONG.cmd` for 60 seconds of PresentMon and ADLX data. Keep the game in front throughout that capture. Repeat under the same conditions before drawing conclusions. The clock tool was tested by replaying the prior capture. A fresh fan-control comparison is pending.

## Local build

Use Python 3.11+ on Windows, with the original Boot Camp R6.4 ZIP, the AMD 26.12.1 installer matching the pinned hash, [26.11.2 Toolkit 1 Offline Menu](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/tag/v26.11.2-r64-toolkit.1), and [PresentMon 2.6.1](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.1) x64 and its matching license. The older rollback archive is pinned by digest. Toolkit 2 has a different hash. The tools and both recovery files can also be sourced from the extracted 26.12.1 archive.

After reviewing and accepting applicable terms, run from this directory with the paths to your local files.

```powershell
python build.py --r64-zip R64.zip --amd-26121 Adrenalin.exe --rollback Menu26112.7z --presentmon PresentMon-2.6.1-x64.exe --license-file PresentMon-LICENSE.txt --output C:\R64New --accept-amd-eula
```

The builder checks 194 payload files, including the rebuilt INF, against [the reference manifest](tested-payload-sha256.json). The build report describes static checks only. Use a fresh output directory. See [third-party terms](../../NOTICE.md).

## 实测说明

以上数据来自一台 Mac 的历史接电测试，分辨率、镜头、充电功率和热机过程有差异。两版都出现降频，不能据此判断哪版更稳定。26.12.1 采样开始十分钟后共有 402.55 秒有效前台数据，超过 1000 MHz 的时间占比为 0%。事件 37 确认 CPU 受到固件限制，GPU 降频的具体原因仍待验证。

在同一存档、相同视角和相同分辨率下，接电后运行 `TEST-WUKONG-CLOCKS.cmd`，8 秒内切回游戏。16 分钟后查看 `State/Clocks-*/clocks.json`，第二组数据跳过前 600 秒。工具会排除后台、跨窗口尺寸和过长采样间隔。空值表示有效数据不足。工具已用历史数据验证，尚未完成调整风扇后的新一轮实测。
