# Falcon 26.7.1 GUI guide

## Before you start

This guide applies only to `MacBookPro16,4` with `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`. Keep the Mac connected to power and save current work before either restart.

You need these two files only for the first local build:

1. Exact official `whql-amd-software-adrenalin-edition-26.7.1-win11-a.exe`.
2. AMD-signed compatible `amdkmdag.sys` version `30.0.21030.1003` with SHA-256 `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF`.

The tool does not fetch a mystery driver, certificate or kernel. It rejects every unexpected hash.

The AMD 26.7.1 release page is linked from the GUI for provenance: <https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-7-1.html>. A complete personal kit does not use that link during installation; all required payload is already local.

## The one-button wizard

The large card on the left is the normal workflow. It displays one recommended action, a seven-stage progress line and a plain-language explanation. Complete the requested file selection during the first stage, then use only that large button. The wizard reads saved security, rollback and validation state when reopened after a restart, so it resumes at the correct stage instead of starting over.

The smaller manual buttons are collapsed under **Advanced recovery controls**. They are for troubleshooting only.

Language follows the Windows UI language by default; theme follows the Windows app light/dark setting. Header controls cycle **System → English → Chinese** and **System → Light → Dark**. Overrides are remembered, and System theme mode notices changes while the GUI remains open.

When `KIT-MANIFEST.json` and the exact full payload are present beside the GUI, a green **Complete offline package detected** banner replaces all source-file controls. The seven-stage builder becomes a six-stage installer: **Validate → Prepare → F7 → Install → Restart → Verify**. No picker, original installer or download is used in this mode.

## A. Build once

1. Open `START-GUI.cmd` and approve the Administrator prompt.
2. Use the first Browse button for the official AMD installer.
3. Use the second Browse button for the compatible kernel.
4. Choose a new, empty destination for **Personal offline kit**.
5. Open and accept the AMD EULA, then click the large **Build kit** button.
6. Wait for “Completed”. Extraction can take several minutes. The final driver must contain 188 files and the exact expected INF/kernel hashes.

Keep the resulting folder as your private recovery kit. It includes AMD material and is not a public redistribution artifact.

## B. Prepare Windows security

1. Click the large button; the wizard validates the kit.
2. Click it again when it changes to **Prepare security**. The tool saves the current Memory Integrity setting, then configures it off for the next special boot.
3. Click it again when it changes to **Open Advanced Startup**, then choose:

```text
Troubleshoot → Advanced options → Startup Settings → Restart
7 or F7: Disable driver signature enforcement
```

This is not permanent test mode. Do not use `bcdedit /set testsigning on`.

## C. Install and verify

1. In the F7 Windows session, reopen `START-GUI.cmd`.
2. Select your offline-kit folder if it was not detected.
3. Click the large **Install driver + AMD Software** button. The engine binds the exact hardware ID, validates the active kernel and directly upgrades the fixed-hash AMD Settings/DVR/WVR MSI packages.
4. When installation completes, the large button changes to **Restart normally**. Click it; do not select F7 this time.
5. Reopen the GUI and click the large **Verify after reboot** button. A successful verification is saved, and the wizard shows **Installation complete** on later launches.

Verification succeeds only when:

- the current `BootId` differs from the install boot;
- the display device has `ProblemCode=0`;
- `oem*.inf` identifies the exact Falcon 26.7.1 INF;
- the service is `amduw23g-201163-242f9a0a`;
- the running kernel version/hash are exact;
- Memory Integrity configured on implies HVCI is running;
- AMD Settings MSI is `2026.0713.1703.2068`.

## Recovery buttons

- **AMD Software only** retries only the fixed-hash user interface MSI stage.
- **Restore Memory Integrity** restores the saved registry setting if installation stopped early.
- **Rollback driver** rebinds the recorded pre-install OEM INF when it remains in Driver Store, or removes Falcon and asks Windows to rescan.

Never delete arbitrary `oem*.inf` packages or import third-party root certificates to make this driver appear WHQL signed.
