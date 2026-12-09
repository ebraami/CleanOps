# CleanOps — High-Level Design (HLD) Package

**Status:** Locked HLD Baseline (Ready for Physical Schema & Low-Level Design / LLD)  
**Updated:** December 9, 2026

---

## Directory Index

### `01_Requirements_and_Use_Cases/`
- **`Requirement Document.docx`** — Authoritative domain rules, onboarding/capacity/`InviteCode` flows, automatic optimal + second-optimal Area geo-routing, dual-track Tickets, Citizen soft-delete, and all **12 entities / 90 attributes**.
- **`Business case diagram.pdf`** — High-level business process scope across Citizen, Company Manager, Operations Manager, Team Member, and Platform Admin.
- **`Use case.pdf`** — 2-page detailed UML Use Case specification (Page 1: Citizen Mobile View; Page 2: Operations, Company Management & Platform Admin Web View).

### `02_System_Context_and_Processes/`
- **`System_Context.drawio.pdf`** — DFD Level 0 System Context Diagram (5 human role groups + `Google Auth`, `Object Storage`, and `AI Service (YOLOv8)`).
- **`Workflow Activity.drawio.pdf`** — End-to-end swimlane workflow activity (`Area Served?` coverage check, `ANALYZED` vs `PENDING_AI` fallback, routing, dispatch, cleanup proof, and approval/rework).
- **`State_Machines/`**
  - `Report State Machine.drawio.pdf` (`SUBMITTED`, `ANALYZED`, `PENDING_AI`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW`, `RESOLVED`, `REOPENED`, `CANCELLED` — includes Assignment cancellation revert & 2nd-optimal re-routing)
  - `Assignment State Machine.drawio.pdf` (`ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW`, `COMPLETED`, `CANCELLED`)
  - `Ticket State Machine.drawio.pdf` (`OPEN`, `IN_REVIEW`, `ESCALATED`, `RESOLVED`, `CLOSED`, `CANCELLED` — dual-track Company `REPORT_ISSUE` vs Admin `GENERAL_APP_FEEDBACK` + resolution rejection loop)
  - `Application State Machine.drawio.pdf` (`PENDING`, `APPROVED`, `REJECTED`, `WITHDRAWN`)

### `03_Architecture_and_Deployment/`
- **`CleanOps component diagram v2.drawio.pdf`** — UML Component Architecture covering `CleanOps Mobile App` (Flutter iOS/Android for 4 operational roles), `CleanOps Admin Web App` (Flutter Web Dashboard for Platform Admin), `CleanOps Backend` (Spring Boot Modular Monolith with wired `IData` and internal `«use»` dependencies), `Firebase Storage`, `Google Auth`, `PostgreSQL`, and `AI Classification Service`.
- **`Deployment diagram.drawio.pdf`** — Runtime deployment topology separating Mobile App, Admin Web Browser, Firebase Cloud, Google Auth, and hosted server infrastructure (`PostgreSQL`, `cleanops-backend.jar`, `FastAPI + YOLOv8`).
- **`ADR_and_NFR_Rationale.docx` / `.pdf`** — MADR `ADR-001` through `ADR-006` and ISO/IEC 25010 Non-Functional Requirements matrix.

### `04_Data_Modeling/`
- **`Conceptual ERD.pdf`** — Peter Chen Conceptual ERD (`12` entities, `27` relationships, optional vs mandatory participation including Company Setup Mode and optional `Ticket → Refers → Report`).
- **`Logical ERD.pdf`** — Peter Chen DBMS-Independent Logical ERD (`12` entities, `27` relationships, **`90` attributes** with underlined PKs).
- **`Logical_Data_Dictionary.docx` / `.pdf`** — Complete DBMS-independent logical data dictionary aligned `1:1` with `Requirement Document.docx` and `Logical_ERD.drawio`.

### `05_Security_and_RBAC/`
- **`RBAC_and_Data_Access_Matrix.xlsx` / `.pdf`** — NIST RBAC role & SoD definitions (`R1`–`R5`), OWASP Authorization & Data-Scope Matrix (`AC-01`–`AC-20`), and PEP/PDP enforcement rules.

### `06_Drawio_Editable_Sources/`
All editable `.drawio` XML source files matching the exported PDFs above:
- `CleanOps_business_use_case_v4.drawio`
- `Use_case_complete.drawio`
- `System_Context.drawio`
- `States_and_Workflow.drawio`
- `CleanOps_component_diagram_v2.drawio`
- `Deployment_diagram.drawio`
- `Conceptual_ERD.drawio`
- `Logical_ERD.drawio`

---

## Locked Baseline Rules Entering LLD
1. **Clients:** Unified Flutter Mobile App (4 operational roles) + Separate Flutter Web Admin Dashboard (`Platform Admin`), sharing stateless time-scoped JWT auth (`ADR-002`/`003`).
2. **Data Integrity & Zero-Loss:** Soft-delete Citizen (`AccountStatus = DELETED` + PII anonymization); pre-save Report in PostgreSQL before synchronous FastAPI+YOLOv8 scoring (`PENDING_AI` fallback on timeout/error).
3. **Resilient Routing & Dispatch:** Geo-routing targets active `Company && Area && Team` within `CoverageRadiusKm` (shortest distance + `ZoneCode` tie-breaker); cancelling an `Assignment` reverts `Report` to `ANALYZED`/`PENDING_AI` and re-routes to the 2nd optimal active Team.
4. **Dual-Track Support Tickets:** `REPORT_ISSUE` (linked `ReportID` → Company Ops Manager / Escalated Company Manager) vs `GENERAL_APP_FEEDBACK` (`ReportID = NULL` → Platform Admin).
5. **Next Phase (LLD):** Physical Database Schema (`PostgreSQL` DDL, FKs, indexes), Spring Boot Package/Class Structure, REST OpenAPI Contracts, AI Integration Timeout/Retry Contract, and Screen Wireframes/Navigation Flows.
