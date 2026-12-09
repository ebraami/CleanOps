# CleanOps Test & Verification Suites

All automated verification targets follow **[LLD Step 18 — Testing Strategy & Defense Acceptance Criteria](../docs/LLD/18_Testing_Strategy_and_Acceptance_Criteria/Testing_Strategy_and_Acceptance_Criteria.pdf)**.

| Suite Location | Framework & Scope | How to Run |
| :--- | :--- | :--- |
| **`ai/tests/`** | `pytest` (`test_inference_api.py`, `test_detect_url_contract.py`, `test_pipeline_e2e.py`, `test_severity.py`) | From repo root (`pytest.ini` configures `pythonpath = .`): `pytest -v` |
| **`backend/src/test/`** | JUnit 5 + Spring MockMvc (`AuthControllerTest`, `UserControllerTest`, `JwtAuthenticationFilterTest` + upcoming `AC-01..AC-20` & `WireMock` suites) | From `backend/`: `mvn test` *(requires JDK 17 + Maven / Testcontainers for PostgreSQL integration)* |
| **`backend/migrations/03_verify_schema.sql`** | PostgreSQL `12`-table, `25`-FK, `CHECK` & seed verification script | `psql -d cleanops_db -v ON_ERROR_STOP=1 -f backend/migrations/03_verify_schema.sql` |
| **`tests/security/`** | Curl shell smoke test for HTTP API auth boundaries | `./tests/security/auth_security_test.sh [API_BASE_URL]` |
| **`frontend/mobile/test/`** & **`frontend/admin_web/test/`** | `flutter_test` + `go_router` role/status guard & integration tests | `flutter test` inside each app directory |
