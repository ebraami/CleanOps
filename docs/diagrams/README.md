# CleanOps V1 — Architecture, ERD & Implementation Diagrams

This folder is the **authoritative visual & schema blueprint** for the Semester 1 V1 implementation (**Flutter + Java Spring Boot + PostgreSQL + Firebase Storage URLs + FastAPI YOLOv8n AI**).

---

## 1. System Architecture
![CleanOps V1 System Architecture](./system-architecture.svg)

- **Flutter App** handles UI and uploads photos directly to **Firebase Storage** (returning an HTTPS `imageUrl`).
- **Spring Boot (`:8080`)** handles auth/roles, report CRUD, PostgreSQL persistence, and calls the AI service.
- **FastAPI AI (`:8000`)** exposes `POST /api/v1/detect-url` (and `POST /api/v1/detect`), runs `yolov8n_cleanops_best.pt`, and returns `severity.score`, `severity.level`, `dominant_class`, and `report_flags`.

---

## 2. Database ERD & SQL Schema
![CleanOps V1 PostgreSQL ERD](./erd-database-schema.svg)

Ready-to-run PostgreSQL DDL: [`schema_v1.sql`](./schema_v1.sql)

---

## 3. Main Flow Sequence (Login → Report → See → Handle → Solve)
![CleanOps V1 Main Flow Sequence](./sequence-main-flow.svg)

### Backend Endpoint Summary
| Action | Method & Path | Allowed Roles | Key Behavior |
|---|---|---|---|
| **Health** | `GET /health` | Public | Liveness check (`200 OK`) |
| **Sign-up** | `POST /api/v1/auth/signup` | Public | Hash password (BCrypt), force `CITIZEN`, return `AuthResponse` (`accessToken`, `user`) |
| **Login** | `POST /api/v1/auth/login` | Public | Verify password, return `AuthResponse` (`accessToken`, `expiresIn`, `user`) |
| **Profile** | `GET /api/v1/users/me` | All authenticated | Return logged-in user profile + role |
| **Report** | `POST /api/v1/reports` | `CITIZEN` | Save `SUBMITTED` + `BEFORE` URL → call AI `/api/v1/detect-url` → `ANALYZED` (or `PENDING_AI` if AI fails) |
| **See (Own)** | `GET /api/v1/reports/mine` | `CITIZEN` | List caller's reports with images & status |
| **See (Queue)** | `GET /api/v1/reports` | `OPERATOR`, `TEAM_MEMBER` | List all reports sorted by `severity_score DESC` |
| **See (One)** | `GET /api/v1/reports/{id}` | Owner or Staff | Report details + `status_history` timeline |
| **Handle** | `POST /api/v1/reports/{id}/handle` | `OPERATOR`, `TEAM_MEMBER` | Transition to `IN_PROGRESS` + log `status_history` |
| **Solve** | `POST /api/v1/reports/{id}/resolve` | `OPERATOR`, `TEAM_MEMBER` | Require `afterImageUrl`, save `AFTER` image, transition to `RESOLVED` |

---

## 4. Report Lifecycle State Machine
![CleanOps V1 Report State Machine](./report-state-machine.svg)
