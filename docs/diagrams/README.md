# CleanOps V1 — Complete Architecture, UML & Implementation Diagrams

This folder is the **authoritative visual & schema blueprint** for CleanOps (**Flutter + Java Spring Boot + PostgreSQL + Firebase Storage URLs + FastAPI YOLOv8n AI**), covering both **active engineering implementation** and **Semester 1 Gate defense documentation**.

Every diagram is provided as a crisp **vector `.svg`** (for GitHub/web) and a **high-resolution 2× `.png`** in [`png/`](./png/) (for Word reports and PowerPoint/Google Slides).

---

## Quick Index (11 Diagrams + SQL Schema)

| # | Diagram | Target Audience | SVG | 2× PNG |
|---|---|---|---|---|
| 01 | **System Architecture** (4-Tier Overview) | All Teams / Gate | [`system-architecture.svg`](./system-architecture.svg) | [`system-architecture.png`](./png/system-architecture.png) |
| 02 | **System Context & Scope Boundaries** (Term 1 vs Term 2) | Gate / Product | [`context-and-boundaries.svg`](./context-and-boundaries.svg) | [`context-and-boundaries.png`](./png/context-and-boundaries.png) |
| 03 | **UML Use Case Diagram** (Actors & Permissions) | Gate / QA | [`use-case-diagram.svg`](./use-case-diagram.svg) | [`use-case-diagram.png`](./png/use-case-diagram.png) |
| 04 | **PostgreSQL Relational ERD** (7 Core Tables + AI Fields) | Backend / DB | [`erd-database-schema.svg`](./erd-database-schema.svg) | [`erd-database-schema.png`](./png/erd-database-schema.png) |
| 05 | **Authentication, JWT & RBAC Matrix** | Backend / Security | [`auth-and-security-flow.svg`](./auth-and-security-flow.svg) | [`auth-and-security-flow.png`](./png/auth-and-security-flow.png) |
| 06 | **Main Flow Sequence** (`Login → Report → See → Handle → Solve`) | Backend / Mobile | [`sequence-main-flow.svg`](./sequence-main-flow.svg) | [`sequence-main-flow.png`](./png/sequence-main-flow.png) |
| 07 | **Report Lifecycle State Machine** | Backend / Mobile | [`report-state-machine.svg`](./report-state-machine.svg) | [`report-state-machine.png`](./png/report-state-machine.png) |
| 08 | **AI Detection & Severity Pipeline** (`YOLOv8n + union_area`) | AI / Gate | [`ai-pipeline-architecture.svg`](./ai-pipeline-architecture.svg) | [`ai-pipeline-architecture.png`](./png/ai-pipeline-architecture.png) |
| 09 | **Priority Ranking & Geospatial Hotspot Engine** | AI / Backend / Gate | [`priority-and-hotspot-engine.svg`](./priority-and-hotspot-engine.svg) | [`priority-and-hotspot-engine.png`](./png/priority-and-hotspot-engine.png) |
| 10 | **Flutter Mobile Navigation & Screen Map** | Mobile (Flutter) | [`mobile-navigation-and-screens.svg`](./mobile-navigation-and-screens.svg) | [`mobile-navigation-and-screens.png`](./png/mobile-navigation-and-screens.png) |
| 11 | **Live Server Deployment Topology** (Docker Compose + Cloud) | DevOps / Gate | [`deployment-topology.svg`](./deployment-topology.svg) | [`deployment-topology.png`](./png/deployment-topology.png) |
| — | **Authoritative PostgreSQL DDL** (`schema_v1.sql`) | Backend / DB | [`schema_v1.sql`](./schema_v1.sql) | — |

---

## Backend Endpoint Contract Summary (Aligned with `backend/ARCHITECTURE.md`)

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

## Visual Previews

### 01 · System Architecture
![CleanOps V1 System Architecture](./system-architecture.svg)

### 02 · System Context & Scope Boundaries
![CleanOps V1 System Context & Scope Boundaries](./context-and-boundaries.svg)

### 03 · UML Use Case Diagram
![CleanOps V1 UML Use Case Diagram](./use-case-diagram.svg)

### 04 · PostgreSQL Relational ERD
![CleanOps V1 PostgreSQL ERD](./erd-database-schema.svg)

### 05 · Authentication, JWT & RBAC Matrix
![CleanOps V1 Auth and RBAC](./auth-and-security-flow.svg)

### 06 · Main Flow Sequence (`Login → Report → See → Handle → Solve`)
![CleanOps V1 Main Flow Sequence](./sequence-main-flow.svg)

### 07 · Report Lifecycle State Machine
![CleanOps V1 Report State Machine](./report-state-machine.svg)

### 08 · AI Detection & Severity Pipeline
![CleanOps V1 AI Pipeline](./ai-pipeline-architecture.svg)

### 09 · Priority Ranking & Geospatial Hotspot Engine
![CleanOps Priority and Hotspot Engine](./priority-and-hotspot-engine.svg)

### 10 · Flutter Mobile Navigation & Screen Map
![CleanOps V1 Mobile Navigation](./mobile-navigation-and-screens.svg)

### 11 · Live Server Deployment Topology
![CleanOps V1 Deployment Topology](./deployment-topology.svg)
