# CleanOps Public Website

Zero-dependency static HTML5, CSS3, and vanilla JavaScript landing website under `frontend/landing/`. Features:
- **Night / Dark Mode** toggle (zero-flash preference persistence)
- **BOSS Interactive Guide** (`assets/js/boss.js`, `assets/css/boss.css`) with first-visit Spotlight Intro (`?intro=1` to replay), cursor-tracking eyes, scroll narration, and offline FAQ chat
- **Interactive Before/After sliders**, 3D Hero perspective tilt, spotlight hover sheen, button shimmer sweep, sliding role pill indicator, and scroll reveals
- **Direct signed APK downloads** wired to GitHub Release [`v1.0.0`](https://github.com/ebraami/CleanOps/releases/tag/v1.0.0)

## Routes
| Route | File |
|---|---|
| `/` | `index.html` |
| `/roles/` | `roles/index.html` |
| `/download/` | `download/index.html` |
| `/partners/` | `partners/index.html` |
| `/support/` | `support/index.html` |
| `/privacy/` | `privacy/index.html` |
| `/terms/` | `terms/index.html` |
| `/404.html` | `404.html` |

## Local Preview
```bash
python -m http.server 8090 --directory frontend/landing
```
Open `http://127.0.0.1:8090/?intro=1` to watch the BOSS Spotlight Intro sequence.

## Embedded Release Metadata
- **Release:** [https://github.com/ebraami/CleanOps/releases/tag/v1.0.0](https://github.com/ebraami/CleanOps/releases/tag/v1.0.0)
- **Direct APK:** [https://github.com/ebraami/CleanOps/releases/download/v1.0.0/CleanOps-v1.0.0.apk](https://github.com/ebraami/CleanOps/releases/download/v1.0.0/CleanOps-v1.0.0.apk)
- **Size:** `69.2 MB` (`72,606,233 bytes`) · **Min Android:** `7.0 (API 24)`
- **SHA-256:** `6fd34041cf6f719d518f1714ad5eb9ec52d722cb57d1f9a5d81c4642e1212155`

## Live Deployment
Deployed automatically to **GitHub Pages** via `.github/workflows/deploy-landing.yml` on merges to `main` touching `frontend/landing/**` (zero build step).
