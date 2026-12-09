# CleanOps Low-Level Design (LLD) Package

Authoritative Low-Level Design specifications derived strictly 1:1 from the finalized **[CleanOps HLD Package](../HLD/README.md)** (`12` entities, `90` domain attributes, `20` OWASP/RBAC permissions `AC-01..AC-20`, `ADRs 001â€“007`).

> **Note on Step 10 (Module & Package Design):** Per project track ownership, internal Backend/Flutter/AI package & folder structure (Step 10) is designed directly by each implementation track team against Steps **11â€“18** below.

## Directory Index (Steps 11 â†’ 18)

| Folder | LLD Step | Primary Deliverables | Verification Status |
| :--- | :--- | :--- | :--- |
| [`11_Physical_Database_Design/`](./11_Physical_Database_Design) | **Step 11** â€” Physical PostgreSQL Schema, Seed & ERD | `01_schema.sql`, `02_seed.sql`, `03_verify_schema.sql`, `Physical_ERD.drawio`, `Physical ERD.pdf`, `Physical_Database_Design.docx/.pdf` | 12 tables, 115 cols, 25 FKs verified statically; live DB check deferred |
| [`12_Domain_Classes_and_Business_Logic/`](./12_Domain_Classes_and_Business_Logic) | **Step 12** â€” Domain Classes, Enums, State Guards & Algorithms | `Domain_Classes.drawio/.pdf`, `Domain_Classes_and_Business_Logic.docx/.pdf` | 12 domain classes, 11 enums, 4 state machines, 7 core algorithms |
| [`13_AI_Service_Integration_Contract/`](./13_AI_Service_Integration_Contract) | **Step 13** â€” AI Integration Contract & Fallback Behavior | `ai-service-openapi.yaml`, `AI_Integration_and_Fallback_Spec.docx/.pdf` | Valid OpenAPI 3.1 aligned with `ai/inference/app.py` |
| [`14_REST_API_Contract/`](./14_REST_API_Contract) | **Step 14** â€” REST API Contract, DTOs, Errors & JWT | `cleanops-api-openapi.yaml`, `REST_API_Contract.docx/.pdf` | Valid OpenAPI 3.1 (`45` paths, `56` HTTP operations), RFC 7807 |
| [`15_Security_Implementation_and_Config/`](./15_Security_Implementation_and_Config) | **Step 15** â€” Security Spec, Filter Chain & Storage Rules | `application-security-spec.yml`, `firebase_storage.rules`, `Security_Implementation_and_Config.docx/.pdf` | Valid YAML, `firebase_storage.rules` (`<=10MB`, write-once), OWASP guards |
| [`16_Critical_Sequence_Diagrams/`](./16_Critical_Sequence_Diagrams) | **Step 16** â€” 4 Critical End-to-End Sequence Diagrams | `Seq1..Seq4` (`.drawio` + single-page A3 `.pdf`) | All 4 flows cross-linked to Steps 11â€“15 |
| [`17_Flutter_Navigation_and_Screen_API_Mapping/`](./17_Flutter_Navigation_and_Screen_API_Mapping) | **Step 17** â€” Flutter Mobile + Admin Web Navigation & API Map | `Flutter_Navigation_Diagram.drawio/.pdf`, `Flutter_Navigation_and_Screen_API_Mapping.docx/.pdf` | Covers Mobile (`4` operational roles + gates) & Admin Web (`PLATFORM_ADMIN`) |
| [`18_Testing_Strategy_and_Acceptance_Criteria/`](./18_Testing_Strategy_and_Acceptance_Criteria) | **Step 18** â€” Testing Strategy & Defense Acceptance Criteria | `Testing_Strategy_and_Acceptance_Criteria.docx/.pdf` | 5-layer test pyramid + `AC-DEF-01..07` defense sign-off gates |

## Architectural & Design Rules Locked
- **Unified Primary Keys:** `UUID` (`DEFAULT gen_random_uuid()` via `pgcrypto`) across all 12 PostgreSQL tables.
- **Physical Storage Types:** `VARCHAR` columns constrained by explicit `CHECK` constraints (`01_schema.sql`), exact 12 HLD entities, 25 FKs, partial unique index `uq_active_assignment_per_report`.
- **Two Flutter Clients:** **CleanOps Mobile App** (4 operational roles + onboarding gates) and separate **CleanOps Admin Web App** (`PLATFORM_ADMIN` only).
- **Host-Agnostic Credentials (`ADR-006`):** All secrets and service endpoints injected via environment variables (`application-security-spec.yml`).

