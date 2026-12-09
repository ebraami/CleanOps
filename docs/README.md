# CleanOps Documentation Hub

Welcome to the CleanOps repository documentation index. All new engineering work MUST follow the finalized **HLD** and **LLD** packages below.

## Authoritative Engineering Design (Single Source of Truth)
- **[High-Level Design (`./HLD/README.md`)](./HLD/README.md)** — Authoritative Requirements & Use Cases (`12` entities, `90` attributes), Business & Technical Use Case diagrams, Conceptual ERD, Context & Component Architecture, System State & Flow diagrams, ADRs (`001–007`), NFRs, and OWASP RBAC Matrix (`AC-01..AC-20`).
- **[Low-Level Design (`./LLD/README.md`)](./LLD/README.md)** — Implementation blueprints (Steps `11 → 18`; Step `10` package structure is owned by each track team):
  1. [Step 11 — Physical PostgreSQL Schema (`01_schema.sql`, `02_seed.sql`, `03_verify_schema.sql` & Physical ERD)](./LLD/11_Physical_Database_Design)
  2. [Step 12 — Core Domain Classes, Enums, State Guards & Algorithms](./LLD/12_Domain_Classes_and_Business_Logic)
  3. [Step 13 — AI Service Integration Contract (`ai-service-openapi.yaml` & Fallback Spec)](./LLD/13_AI_Service_Integration_Contract)
  4. [Step 14 — Core REST API Contract (`cleanops-api-openapi.yaml`: `45` paths, `56` HTTP operations)](./LLD/14_REST_API_Contract)
  5. [Step 15 — Security Implementation, `application-security-spec.yml` & `firebase_storage.rules`](./LLD/15_Security_Implementation_and_Config)
  6. [Step 16 — 4 Critical UML Sequence Diagrams (`.drawio` + `.pdf`)](./LLD/16_Critical_Sequence_Diagrams)
  7. [Step 17 — Flutter Navigation (`GoRouter` Mobile 4 Roles + Admin Web) & Screen-to-API Map](./LLD/17_Flutter_Navigation_and_Screen_API_Mapping)
  8. [Step 18 — Testing Strategy & Defense Acceptance Criteria (`AC-DEF-01..07`)](./LLD/18_Testing_Strategy_and_Acceptance_Criteria)

## AI Benchmarks, QA Audits & Project Governance
- **AI Analytics & Model Evaluation (`./analytics/`)** — YOLOv8n evaluation metrics, confusion matrix analysis, and TACO dataset breakdown.
- **QA & Contract Verification (`./qa/`)** — Real-street AI benchmark (`ai_real_street_benchmark.md`) and AI/Backend contract + SSRF audit (`ai_backend_contract_report.md`).
- **Portal Memory & Task ADRs (`./architecture/decisions/` & `./agent-memory/`)** — CleanOps Graduation Project Hub operational ADRs and memory files (`scripts/sync_project_memory.py`).

## Archived Pre-Rework Material
- **[`_archive_pre_rework/`](./_archive_pre_rework/README_ARCHIVED.md)** — Superseded November / early-December drafts (`8`-table `schema_v1.sql`, old `3`-role diagrams, fragmented requirements). Kept strictly for historical git continuity; **do not implement against `_archive_pre_rework/`**.
