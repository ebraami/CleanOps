# Installation & File Verification

## 1. Download the Official APK
Download the latest stable signed build directly from GitHub Releases:
- **Direct APK:** [CleanOps-v1.0.0.apk](https://github.com/ebraami/CleanOps/releases/download/v1.0.0/CleanOps-v1.0.0.apk)
- **Size:** `69.2 MB` (`72,606,233 bytes`)
- **Compatibility:** Android 7.0 (API 24) or newer

## 2. Install on Android
1. Tap the downloaded `CleanOps-v1.0.0.apk` notification (or open it from your **Files / Downloads** folder).
2. If Android displays *"For your security, your phone isn't allowed to install unknown apps from this source"*, tap **Settings** and enable **Allow from this source** for your browser or file manager.
3. Return and tap **Install**.
4. Open **CleanOps** from your home screen.

> **Updating from an older test build:** If Android shows an incompatible signature error while installing over an older debug APK, uninstall the previous version first, then install `CleanOps-v1.0.0.apk`.

## 3. Permissions Used
- **Camera & Photos:** Capturing street waste reports and Before/After cleanup proof.
- **Location:** Placing the report pin accurately so it routes to the right service district.
- **Internet / Network:** Syncing tasks, maps, AI assessment results, and uploaded evidence.

## 4. Verify File Integrity (SHA-256)
For IT teams and evaluators verifying the authenticity of the package, compare the SHA-256 digest against:

```text
6fd34041cf6f719d518f1714ad5eb9ec52d722cb57d1f9a5d81c4642e1212155
```

**Windows (PowerShell):**
```powershell
(Get-FileHash -Path .\CleanOps-v1.0.0.apk -Algorithm SHA256).Hash.ToLower()
```

**macOS / Linux:**
```bash
shasum -a 256 CleanOps-v1.0.0.apk
# or
sha256sum CleanOps-v1.0.0.apk
```
