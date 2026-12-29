# Troubleshooting & FAQ

### Installation fails with "App not installed as package appears to be invalid" or signature conflict
- Verify the APK finished downloading completely (`69.2 MB` / `72,606,233 bytes`).
- If an older debug/unsigned CleanOps build is already installed, uninstall it first, then install `CleanOps-v1.0.0.apk`.
- Check the SHA-256 digest on [Installation & Verification](Installation-and-Verification).

### Google Sign-In doesn't complete
- Confirm your device has an active internet connection and up-to-date Google Play Services.
- Google Sign-In is for **Citizen** accounts. Staff accounts (`COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER`) sign in with email and password.

### Crew member sees "Crew account is not configured"
- Ensure your **Company Manager** has: (1) assigned your account to a team, (2) paired that team with a service area, and (3) set **both** the team and service area to **Active**.
- Refresh or sign out and back in after the manager updates the configuration.

### AI assessment shows "Pending AI" or manual review
- CleanOps never drops submitted reports. If the vision analysis service is busy or temporarily unreachable, the report stays saved and routes to your local operations manager for manual triage.

### Location pin is inaccurate
- Enable **High Accuracy GPS / Location Services** on Android.
- On the report map screen, drag the map pin manually or use the **search bar** to pick the exact street or landmark.

### Where can I verify releases or report a bug?
- **Releases:** [github.com/ebraami/CleanOps/releases](https://github.com/ebraami/CleanOps/releases)
- **Issue Tracker:** [github.com/ebraami/CleanOps/issues](https://github.com/ebraami/CleanOps/issues)
