# CleanOps — Complete Architecture, UML, Data & Implementation Reference

This directory is the **Single Source of Truth** for CleanOps (**Flutter Mobile + Java Spring Boot + PostgreSQL + Object Storage + FastAPI YOLOv8n AI**), built around **3 active roles (`CITIZEN`, `OPERATOR`, `TEAM_MEMBER`)** plus `ADMIN`.

Every diagram is provided as both a crisp **vector `.svg`** (for GitHub/web) and a **clean `.png`** in [`png/`](./png/) (ready for Word reports, PowerPoint/Google Slides, and Semester 1 Gate defense).

---

## Authoritative Contracts & Schemas
- **Screen-to-API-to-DB Field Contract:** [`FIELD_CONTRACT.md`](./FIELD_CONTRACT.md) *(every form input mapped 1-to-1 to JSON keys, validations & PostgreSQL columns)*
- **PostgreSQL V1 DDL Script:** [`schema_v1.sql`](./schema_v1.sql) *(7 core tables, seeded AI waste categories, `users.team_id`, `assignments.note`)*
- **Excalidraw Team Meeting Board:** [`team-meeting-board.excalidraw`](./team-meeting-board.excalidraw) *(drag & drop onto [excalidraw.com](https://excalidraw.com/))*

---

## Complete Diagram Catalog (17 Diagrams)

| # | Diagram | Target Audience | SVG | PNG |
|---|---|---|---|---|
| 01 | **System Architecture** (4-Tier + Direct Media Flow) | All Teams / Gate | [`system-architecture.svg`](./system-architecture.svg) | [`png`](./png/system-architecture.png) |
| 02 | **System Context & Scope Boundaries** (Term 1 vs Term 2) | Gate / Product | [`context-and-boundaries.svg`](./context-and-boundaries.svg) | [`png`](./png/context-and-boundaries.png) |
| 03 | **UML Use Case Diagram** (3 Actors + External Services) | Gate / QA | [`use-case-diagram.svg`](./use-case-diagram.svg) | [`png`](./png/use-case-diagram.png) |
| 04 | **UML Domain Class Diagram** (Entities, Enums & Methods) | Backend / Mobile | [`uml-class-diagram.svg`](./uml-class-diagram.svg) | [`png`](./png/uml-class-diagram.png) |
| 05 | **Level-1 Data Flow Diagram (DFD)** | Gate / Systems Analysis | [`data-flow-diagram.svg`](./data-flow-diagram.svg) | [`png`](./png/data-flow-diagram.png) |
| 06 | **PostgreSQL Relational ERD** (7 Core Tables + AI & Team Links) | Backend / DB | [`erd-database-schema.svg`](./erd-database-schema.svg) | [`png`](./png/erd-database-schema.png) |
| 07 | **Screen-to-API-to-DB Field Contract** (Visual Matrix) | UI/UX / Mobile / Backend | [`screen-to-db-field-contract.svg`](./screen-to-db-field-contract.svg) | [`png`](./png/screen-to-db-field-contract.png) |
| 08 | **Complete REST API Contract Cheatsheet** | Mobile / Backend / AI | [`api-contract-overview.svg`](./api-contract-overview.svg) | [`png`](./png/api-contract-overview.png) |
| 09 | **Authentication, JWT & RBAC Matrix** | Backend / Security | [`auth-and-security-flow.svg`](./auth-and-security-flow.svg) | [`png`](./png/auth-and-security-flow.png) |
| 10 | **Main Flow Sequence** (`Signup/Login → Report → Assign → Handle → Solve`) | Backend / Mobile | [`sequence-main-flow.svg`](./sequence-main-flow.svg) | [`png`](./png/sequence-main-flow.png) |
| 11 | **Report Lifecycle State Machine** | Backend / Mobile | [`report-state-machine.svg`](./report-state-machine.svg) | [`png`](./png/report-state-machine.png) |
| 12 | **AI Detection & Severity Pipeline** (`YOLOv8n + union_area`) | AI / Gate | [`ai-pipeline-architecture.svg`](./ai-pipeline-architecture.svg) | [`png`](./png/ai-pipeline-architecture.png) |
| 13 | **Priority Ranking & Geospatial Hotspot Engine** | AI / Backend / Gate | [`priority-and-hotspot-engine.svg`](./priority-and-hotspot-engine.svg) | [`png`](./png/priority-and-hotspot-engine.png) |
| 14 | **Flutter Mobile Navigation & Screen Map** (3 Roles) | UI/UX / Mobile | [`mobile-navigation-and-screens.svg`](./mobile-navigation-and-screens.svg) | [`png`](./png/mobile-navigation-and-screens.png) |
| 15 | **Live Server Deployment Topology** (Docker Compose + Cloud) | DevOps / Gate | [`deployment-topology.svg`](./deployment-topology.svg) | [`png`](./png/deployment-topology.png) |
| 16 | **20-Day Sprint Roadmap & Track Ownership** (Nov 30 → Dec 20) | Team Leader / All | [`sprint-roadmap-and-tracks.svg`](./sprint-roadmap-and-tracks.svg) | [`png`](./png/sprint-roadmap-and-tracks.png) |
| 17 | **4-Role Onboarding & Approval Architecture** (Term 1 vs Term 2) | Gate / Product | [`onboarding-and-approval-flow.svg`](./onboarding-and-approval-flow.svg) | [`png`](./png/onboarding-and-approval-flow.png) |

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

### 09 · Authentication, JWT & RBAC Matrix
![Auth and RBAC](./auth-and-security-flow.svg)

### 10 · Main Flow Sequence (`Login → Report → Assign → Handle → Solve`)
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

### 17 · 4-Role Onboarding & Approval Architecture (Term 1 vs Term 2)
![Onboarding and Approval Flow](./onboarding-and-approval-flow.svg)
