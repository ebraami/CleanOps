# BE-3C verification and Postman guide

Run these commands from the repository's `backend/` directory. The endpoints require an ACTIVE `PLATFORM_ADMIN` JWT. The JWT filter loads the current account from the database, rejects inactive accounts, and supplies the current database role to the request authorization check.

## Suggested pull request

**Title:** `BE-3C: Add platform admin endpoints and JPA verification tests`

**Summary:** Adds platform admin stats and company listing endpoints, category create/update endpoints, active-account KPI counts, OpenAPI contract details, and MockMvc/Hibernate tests for the admin API.

## Postman setup

1. Start the backend and set `baseUrl` to `http://localhost:8080`.
2. Log in as an ACTIVE user whose role is `PLATFORM_ADMIN`; save the returned JWT as `accessToken`.
3. For each request below, use `Authorization: Bearer {{accessToken}}`. Non-admin tokens should receive `403`.
4. In Postman, create these requests (paths are relative to `{{baseUrl}}`).

### 1. Platform dashboard stats

`GET {{baseUrl}}/api/v1/admin/stats/platform`

Expected: `200` and global company, user, report, category, and feedback counts.

### 2. Company list and filters

`GET {{baseUrl}}/api/v1/admin/companies`

Optional filters: `?active=true` or `?search=clean` (can combine them). Expected rows include company info and current occupied Ops Managers, Team Members, and active teams.

### 3. Create a category

`POST {{baseUrl}}/api/v1/admin/categories`

Header: `Content-Type: application/json`

```json
{
  "name": "Electronic Waste",
  "description": "Discarded electrical and electronic equipment",
  "active": true
}
```

Expected: `201`; copy response `id` for the next request. Repeating with a case-only name difference should return `409`.

### 4. Update a category

`PATCH {{baseUrl}}/api/v1/admin/categories/{{categoryId}}`

```json
{
  "description": "Updated description",
  "active": false
}
```

Expected: `200`; unknown ID returns `404`; duplicate name returns `409`.

## Tests

From `backend/`, run `mvn -B test`. `AdminJpaBootAndQueryTest` boots Hibernate against the configured H2 PostgreSQL-mode test database, asserts all 12 entities are mapped, and executes the custom repository queries. `AdminEndpointsControllerTest` exercises the endpoint response codes, query filters, validation, and role guard.
