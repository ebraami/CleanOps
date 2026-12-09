# CleanOps Backend Architecture & Implementation Guide

This guide aligns `backend/` directly with the finalized **[CleanOps HLD](../docs/HLD/README.md)** and **[CleanOps LLD (`Steps 11–18`)](../docs/LLD/README.md)**.

## Architecture Style (ADR-001 & ADR-006)
- **Modular Monolith (Java 17 + Spring Boot 3.2.5):** Single deployable REST API (`/api/v1`) backed by **PostgreSQL 16** (`12` normalized `UUID` tables in `backend/migrations/01_schema.sql`), stateless **JWT (`60m` TTL + `BCrypt(12)`)**, and direct **Flutter $\rightarrow$ Firebase Storage** image uploads (backend issues scoped upload grants only; backend passes HTTPS URLs to the **AI FastAPI YOLOv8** service).
- **Two Client Surfaces:**
  - **CleanOps Mobile App** (`CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER` + Google OAuth for Citizens).
  - **CleanOps Admin Web App** (`PLATFORM_ADMIN`: company approval/rejection, waste category management, platform feedback tickets, global KPIs).

---

## Authoritative Contracts & Specs (Implement Against These)
1. **PostgreSQL Schema (`UUID` 12 tables):** [`migrations/01_schema.sql`](./migrations/01_schema.sql) · [`02_seed.sql`](./migrations/02_seed.sql) · [`03_verify_schema.sql`](./migrations/03_verify_schema.sql)
2. **Domain Classes, State Machines & Algorithms:** [`docs/LLD/12_Domain_Classes_and_Business_Logic/`](../docs/LLD/12_Domain_Classes_and_Business_Logic)
3. **AI Service Client (`2s/12s` timeouts, 2 attempts, `PENDING_AI` + backfill):** [`docs/LLD/13_AI_Service_Integration_Contract/ai-service-openapi.yaml`](../docs/LLD/13_AI_Service_Integration_Contract/ai-service-openapi.yaml)
4. **Core REST API (`45` paths, `56` HTTP ops + RFC 7807 `ProblemDetail`):** [`docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml`](../docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml)
5. **Security Filter Chain, Rate Limits, CORS, SSRF & Firebase Grant Rules:** [`docs/LLD/15_Security_Implementation_and_Config/application-security-spec.yml`](../docs/LLD/15_Security_Implementation_and_Config/application-security-spec.yml)

---

## Current Starter Status (`backend/src/`) — Refactor Roadmap

> **Note:** `backend/src/` currently holds an early Sprint-01 Auth starter (`pom.xml`, H2 test setup, initial `SecurityConfig`, `JwtService`, `JwtAuthenticationFilter`, `AuthController`, `UserController`, and legacy `Long`-PK model classes). Follow the refactoring table below before adding feature code so zero legacy patterns leak into P04 development:

| Existing Starter Component | Action | Target State per LLD Steps 11–18 |
| :--- | :--- | :--- |
| `pom.xml` (`Boot 3.2.5`, `Java 17`, `jjwt 0.12.5`, `postgresql`, `h2`) | **Keep & Extend** | Add `spring-boot-starter-webflux` (or `RestClient`), `google-api-client` (`GoogleIdTokenVerifier`), Firebase Admin SDK (upload grants only), and `bucket4j` (sliding-window rate limit). |
| `migrations/*` (`01_schema.sql`, `02_seed.sql`, `03_verify_schema.sql`) | **Done (Updated)** | Replaced legacy 8-table `BIGINT` DDL with the finalized 12-table `UUID` Step 11 schema. |
| `model/*` (`User`, `Company`, `CleaningTeam`, `Category`, `Report`, `Assignment`, `Image`, `StatusHistory`) | **Replace** | Migrate PKs to `UUID`; remove obsolete `Image` & `StatusHistory` tables; implement all `12` LLD Step 12 entities (`CompanyApplication`, `Company`, `User`, `Area`, `Team`, `Location`, `WasteCategory`, `WasteReport`, `Assignment`, `CleanupProof`, `Ticket`, `AuditLog`). |
| `security/JwtService` & `JwtAuthenticationFilter` | **Upgrade** | Set `jwt.expiration-minutes=60` (`ADR-003`), put `userId` UUID in `sub`, include `{role, accountStatus, companyId, teamId}`, query live `users.account_status` (`DELETED`/`SUSPENDED`/`REJECTED`), and enforce `PreActivationGate` for `PENDING_APPROVAL` Company Managers (`AC-04`). |
| `controller/AuthController` | **Upgrade** | Implement `/auth/login`, `/auth/google`, `/auth/register/citizen`, rate-limited `/auth/invite-code/validate`, `/auth/register/staff` (`SELECT...FOR UPDATE`), and `/auth/register/company-application`; remove legacy `OPERATOR` role. |
| `exception/GlobalExceptionHandler` | **Upgrade** | Replace `{status, error, message}` `ApiError` with RFC 7807 `ProblemDetail` (`type, title, status, detail, instance, code, timestamp, fieldErrors`). |
| Core Feature Modules *(New)* | **Build Next** | Build in dependency order: Step 10 Modular Package Layout $\rightarrow$ Users & `DELETE /users/me` PII Scrub $\rightarrow$ Company Application Review & Capacity/Setup Mode (`1:1` Team+Area activation) $\rightarrow$ `POST /storage/upload-grant` $\rightarrow$ `GeoRoutingService` + `Reports` + Sync YOLOv8 & `@Scheduled` Backfill $\rightarrow$ `Assignments` (Cancel + 2nd-Optimal Re-Route) + `CleanupProofs` + Dual-Track `Tickets` + Role KPIs. |
