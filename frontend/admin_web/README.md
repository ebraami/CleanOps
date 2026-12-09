# CleanOps Admin Web App (`frontend/admin_web`)

Dedicated Flutter Web Dashboard strictly for **`PLATFORM_ADMIN`** governance. Initialize this folder with `flutter create . --platforms=web` when the Web track begins implementation.

## Admin Web Screens & Bound Endpoints (LLD Step 17)
- `/admin/login` $\rightarrow$ `POST /api/v1/auth/login` (rejects non-`PLATFORM_ADMIN` tokens on client guard)
- `/admin/overview` $\rightarrow$ `GET /api/v1/admin/stats/platform`
- `/admin/applications` $\rightarrow$ `GET /api/v1/admin/applications`, `POST .../approve`, `POST .../reject`
- `/admin/companies` $\rightarrow$ `GET /api/v1/admin/companies`
- `/admin/categories` $\rightarrow$ `GET /api/v1/categories`, `POST|PATCH /api/v1/admin/categories/{id}`
- `/admin/tickets` $\rightarrow$ `GET /api/v1/tickets` (`GENERAL_APP_FEEDBACK`, `reportId=NULL`), `POST /tickets/{id}/claim|resolve`
- `/admin/profile` $\rightarrow$ `GET|PATCH /api/v1/users/me`

> **CORS Note (LLD Step 15):** Backend `CorsFilter` whitelists `${CLEANOPS_ADMIN_WEB_ORIGIN}` (plus `http://localhost:*` dev only) with Bearer `Authorization` header auth (`allowCredentials=false`).
