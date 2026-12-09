# CleanOps — Complete Architecture, UML, Data & Implementation Reference

This directory is the **Single Source of Truth** for CleanOps (**Flutter Mobile + Java Spring Boot + PostgreSQL + Firebase Storage URLs + FastAPI YOLOv8n AI**).

### Locked Scope Architecture
- **Term 1 Active (By Dec 20):**
  - **3 Core Dashboards:** Citizen, Operator, and Team Member (`Report → AI /detect-url → Assign → Handle → Solve`).
  - **3 Signup Submission Pages:** Citizen (`ACTIVE` immediately), Operator/Company (`PENDING_APPROVAL`), and Team Member (`PENDING_APPROVAL`) so no signup flow is cut off (with demo Operator/Team accounts pre-activated for testing).
  - **Media & AI Flow:** Flutter uploads `BEFORE`/`AFTER` photos to **Firebase Storage** → gets HTTPS `imageUrl` → sends URL to **Spring Boot** → Spring Boot saves URL in PostgreSQL and calls **FastAPI AI `POST /api/v1/detect-url`**.
- **Term 2 Expansion:** In-app **Admin Review Dashboard** (approve/reject pending companies + email notifications + company/team analytics), Operator crew approval UI, PostGIS hotspots, and local AI retraining.

Every diagram is provided as both a crisp **vector `.svg`** (for GitHub/web) and a **clean `.png`** in [`png/`](./png/) (ready for Word reports, PowerPoint/Google Slides, and Semester 1 Gate defense).

---

## Authoritative Contracts & Schemas
- **Screen-to-API-to-DB Field Contract:** [`FIELD_CONTRACT.md`](./FIELD_CONTRACT.md) *(every form input mapped 1-to-1 to JSON keys, validations & PostgreSQL columns)*
- **PostgreSQL DDL Script:** [`schema_v1.sql`](./schema_v1.sql) *(8 tables: `companies`, `cleaning_teams`, `users`, `categories`, `reports`, `images`, `status_history`, `assignments`)*
- **Excalidraw Team Meeting Board:** [`team-meeting-board.excalidraw`](./team-meeting-board.excalidraw) *(drag & drop onto [excalidraw.com](https://excalidraw.com/))*

---

## Complete Diagram Catalog (17 Diagrams)

| # | Diagram | Target Audience | SVG | PNG |
|---|---|---|---|---|
| 01 | **System Architecture** (4-Tier + Firebase URLs + AI) | All Teams / Gate | [`system-architecture.svg`](./system-architecture.svg) | [`png`](./png/system-architecture.png) |
| 02 | **System Context & Scope Boundaries** (Term 1 vs Term 2) | Gate / Product | [`context-and-boundaries.svg`](./context-and-boundaries.svg) | [`png`](./png/context-and-boundaries.png) |
| 03 | **UML Use Case Diagram** (Actors & External Services) | Gate / QA | [`use-case-diagram.svg`](./use-case-diagram.svg) | [`png`](./png/use-case-diagram.png) |
| 04 | **UML Domain Class Diagram** (Entities, Enums & Methods) | Backend / Mobile | [`uml-class-diagram.svg`](./uml-class-diagram.svg) | [`png`](./png/uml-class-diagram.png) |
| 05 | **Level-1 Data Flow Diagram (DFD)** | Gate / Systems Analysis | [`data-flow-diagram.svg`](./data-flow-diagram.svg) | [`png`](./png/data-flow-diagram.png) |
| 06 | **PostgreSQL Relational ERD** (8 Tables + Term 2 Forward Schema) | Backend / DB | [`erd-database-schema.svg`](./erd-database-schema.svg) | [`png`](./png/erd-database-schema.png) |
| 07 | **Screen-to-API-to-DB Field Contract** (Visual Matrix) | UI/UX / Mobile / Backend | [`screen-to-db-field-contract.svg`](./screen-to-db-field-contract.svg) | [`png`](./png/screen-to-db-field-contract.png) |
| 08 | **Complete REST API Contract Cheatsheet** | Mobile / Backend / AI | [`api-contract-overview.svg`](./api-contract-overview.svg) | [`png`](./png/api-contract-overview.png) |
| 09 | **Authentication, 3 Signups, JWT & RBAC Matrix** | Backend / Security | [`auth-and-security-flow.svg`](./auth-and-security-flow.svg) | [`png`](./png/auth-and-security-flow.png) |
| 10 | **Main Flow Sequence** (`Auth → Firebase → Report → AI → Assign → Solve`) | Backend / Mobile | [`sequence-main-flow.svg`](./sequence-main-flow.svg) | [`png`](./png/sequence-main-flow.png) |
| 11 | **Report Lifecycle State Machine** | Backend / Mobile | [`report-state-machine.svg`](./report-state-machine.svg) | [`png`](./png/report-state-machine.png) |
| 12 | **AI Detection & Severity Pipeline** (`YOLOv8n + union_area`) | AI / Gate | [`ai-pipeline-architecture.svg`](./ai-pipeline-architecture.svg) | [`png`](./png/ai-pipeline-architecture.png) |
| 13 | **Priority Ranking & Geospatial Hotspot Engine** | AI / Backend / Gate | [`priority-and-hotspot-engine.svg`](./priority-and-hotspot-engine.svg) | [`png`](./png/priority-and-hotspot-engine.png) |
| 14 | **Flutter Mobile Navigation & Screen Map** (3 Roles + 3 Signups) | UI/UX / Mobile | [`mobile-navigation-and-screens.svg`](./mobile-navigation-and-screens.svg) | [`png`](./png/mobile-navigation-and-screens.png) |
| 15 | **Live Server Deployment Topology** (Docker Compose + Cloud) | DevOps / Gate | [`deployment-topology.svg`](./deployment-topology.svg) | [`png`](./png/deployment-topology.png) |
| 16 | **20-Day Sprint Roadmap & Track Ownership** (Nov 30 → Dec 20) | Team Leader / All | [`sprint-roadmap-and-tracks.svg`](./sprint-roadmap-and-tracks.svg) | [`png`](./png/sprint-roadmap-and-tracks.png) |
| 17 | **4-Role Onboarding & Approval Architecture** (Term 1 Submissions + Term 2 Admin UI) | Gate / Product | [`onboarding-and-approval-flow.svg`](./onboarding-and-approval-flow.svg) | [`png`](./png/onboarding-and-approval-flow.png) |

---

## Visual Previews

### 01 · System Architecture
![System Architecture](./system-architecture.svg)

### 02 · System Context & Scope Boundaries
![System Context](./context-and-boundaries.svg)

### 03 · UML Use Case Diagram
![UML Use Case](./use-case-diagram.svg)

### 04 · UML Domain Class Diagram
![UML Class Diagram](./uml-class-diagram.svg)

### 05 · Level-1 Data Flow Diagram (DFD)
![Data Flow Diagram](./data-flow-diagram.svg)

### 06 · PostgreSQL Relational ERD
![PostgreSQL ERD](./erd-database-schema.svg)

### 07 · Screen-to-API-to-DB Field Contract
![Field Contract](./screen-to-db-field-contract.svg)

### 08 · Complete REST API Contract Cheatsheet
![API Contract Overview](./api-contract-overview.svg)

### 09 · Authentication, 3 Signups, JWT & RBAC Matrix
![Auth and RBAC](./auth-and-security-flow.svg)

### 10 · Main Flow Sequence (`Auth → Report → AI → Assign → Handle → Solve`)
![Main Flow Sequence](./sequence-main-flow.svg)

### 11 · Report Lifecycle State Machine
![Report State Machine](./report-state-machine.svg)

### 12 · AI Detection & Severity Pipeline
![AI Pipeline](./ai-pipeline-architecture.svg)

### 13 · Priority Ranking & Geospatial Hotspot Engine
![Priority and Hotspot Engine](./priority-and-hotspot-engine.svg)

### 14 · Flutter Mobile Navigation & Screen Map
![Mobile Navigation](./mobile-navigation-and-screens.svg)

### 15 · Live Server Deployment Topology
![Deployment Topology](./deployment-topology.svg)

### 16 · 20-Day Sprint Roadmap & Track Ownership
![Sprint Roadmap](./sprint-roadmap-and-tracks.svg)

### 17 · 4-Role Onboarding & Approval Architecture
![Onboarding and Approval Flow](./onboarding-and-approval-flow.svg)
