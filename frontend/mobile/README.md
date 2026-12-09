# CleanOps Mobile App (`frontend/mobile`)

Flutter Android / iOS application for `CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, and `TEAM_MEMBER`.

## Authoritative Specs
- **Navigation Tree & Screen-to-API Map:** [`docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/Flutter_Navigation_and_Screen_API_Mapping.pdf`](../../docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/Flutter_Navigation_and_Screen_API_Mapping.pdf)
- **Visual Route Guard Graph:** [`docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/Flutter_Navigation_Diagram.pdf`](../../docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/Flutter_Navigation_Diagram.pdf)
- **REST OpenAPI Contract:** [`docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml`](../../docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml)
- **Critical Sequences (`Seq1–Seq4`):** [`docs/LLD/16_Critical_Sequence_Diagrams/`](../../docs/LLD/16_Critical_Sequence_Diagrams)

## Current Starter State
`lib/main.dart` and `pubspec.yaml` currently hold a fresh Flutter project baseline ready for Step 10 module/package scaffolding by the Mobile track.

## Recommended Packages & Integration Rules
- **Routing & State:** `go_router` + `flutter_riverpod` (or `bloc`), enforcing `{isAuthenticated, role, accountStatus}` guards (`/onboarding/pending-company` isolation for `PENDING_APPROVAL` Company Managers).
- **HTTP & Token Storage:** `dio` + `flutter_secure_storage` (stores `60m` stateless JWT; intercepts `401`/`403` cleanly for re-login or account status lockout; parses RFC 7807 `ProblemDetail` `code`, e.g., `422 AREA_NOT_SERVED`, `409 CAPACITY_EXCEEDED`).
- **Google OAuth (`CITIZEN` only):** `google_sign_in` $\rightarrow$ send `idToken` to `POST /api/v1/auth/google`.
- **Direct Media Upload (`ADR-004`):** `image_picker` $\rightarrow$ `POST /api/v1/storage/upload-grant` (`REPORT_BEFORE` or `ASSIGNMENT_AFTER`) $\rightarrow$ `firebase_storage` upload ($\le 10$ MB image) $\rightarrow$ submit resulting HTTPS URL in `POST /api/v1/reports` or `POST /api/v1/assignments/{id}/proofs`.
