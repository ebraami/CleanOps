# CleanOps Frontend Applications

CleanOps uses two decoupled Flutter client targets sharing the same Spring Boot REST API (`/api/v1`) and host-agnostic env configuration (`ADR-006`):

1. **[`mobile/`](./mobile/README.md)** — **CleanOps Mobile App** (Flutter Android & iOS)
   - Serves the `4` operational roles: `CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER`
   - Includes `PENDING_APPROVAL` Company isolation gate (`AC-04`), staff `InviteCode` live check + signup, Google OAuth (`CITIZEN` only), and direct **Firebase Storage** uploads using scoped `/api/v1/storage/upload-grant` tokens (`ADR-004`).
2. **[`admin_web/`](./admin_web/README.md)** — **CleanOps Admin Web App** (Flutter Web Dashboard)
   - Serves **`PLATFORM_ADMIN`** exclusively (`/admin/applications`, `/admin/companies`, `/admin/categories`, `/admin/tickets` `GENERAL_APP_FEEDBACK`, `/admin/overview`).

> **Navigation & API Mapping Contract:** See [`docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/`](../docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping) before creating screens or routes.
