# CleanOps Backend Architecture

This is the proposed backend folder guide for CleanOps using Java, Spring Boot, PostgreSQL, Firebase Authentication, and Firebase Storage.

## Architecture decision

Use a modular monolith: one Spring Boot application and one deployment, organized by business feature. Keep one Maven project while the team is small. Feature packages are logical modules, not separate Maven modules. Add folders when their first real class is ready; do not create empty placeholders.

## Proposed source tree

    backend/
    ├── pom.xml
    ├── migrations/                         Existing SQL location; see Database
    ├── tests/
    │   └── cleanops_api.postman_collection.json
    └── src/
        ├── main/
        │   ├── java/com/cleanops/
        │   │   ├── CleanOpsApplication.java
        │   │   ├── config/
        │   │   │   ├── FirebaseAdminConfig.java
        │   │   │   └── WebConfig.java
        │   │   ├── security/
        │   │   │   ├── FirebaseAuthenticationFilter.java
        │   │   │   ├── FirebaseUserPrincipal.java
        │   │   │   └── SecurityConfig.java
        │   │   ├── common/error/
        │   │   │   ├── ApiError.java
        │   │   │   └── GlobalExceptionHandler.java
        │   │   ├── identity/
        │   │   │   ├── controller/UserController.java
        │   │   │   ├── dto/UserProfileRequest.java
        │   │   │   ├── dto/UserResponse.java
        │   │   │   ├── entity/User.java
        │   │   │   ├── entity/UserRole.java
        │   │   │   ├── repository/UserRepository.java
        │   │   │   └── service/UserProfileService.java
        │   │   ├── report/
        │   │   │   ├── controller/ReportController.java
        │   │   │   ├── dto/CreateReportRequest.java
        │   │   │   ├── dto/ReportResponse.java
        │   │   │   ├── entity/Report.java
        │   │   │   ├── entity/ReportStatus.java
        │   │   │   ├── repository/ReportRepository.java
        │   │   │   └── service/ReportService.java
        │   │   ├── media/
        │   │   │   ├── controller/
        │   │   │   ├── dto/
        │   │   │   ├── service/
        │   │   │   └── storage/
        │   │   │       ├── ObjectStorage.java
        │   │   │       └── firebase/FirebaseObjectStorage.java
        │   │   └── ai/                      Only if backend calls an AI service
        │   │       ├── client/
        │   │       ├── dto/
        │   │       └── service/
        │   └── resources/
        │       ├── application.properties
        │       ├── application-local.properties
        │       └── db/migration/
        │           ├── V1__create_users.sql
        │           └── V2__create_reports.sql
        └── test/
            ├── java/com/cleanops/
            │   ├── identity/
            │   ├── report/
            │   └── security/
            └── resources/application-test.properties

## Folder responsibilities

- config: application-wide setup, Firebase Admin initialization, and CORS.
- security: Firebase ID-token verification, the authenticated principal, and route access rules.
- common/error: shared API error format and exception mapping; keep this small.
- identity: the CleanOps profile and application role stored in PostgreSQL.
- report: report creation, ownership, location, status changes, and queries.
- media: upload coordination and the Firebase Storage adapter.
- ai: calls to an AI service, only if this integration belongs in the backend.
- resources: Spring configuration and database migration scripts.
- src/test: automated tests arranged by feature.
- tests: manual API artifacts such as Postman collections.

Inside a feature, controllers handle HTTP, DTOs define request/response shapes, services implement use cases and business rules, entities represent persisted records, and repositories access PostgreSQL. Controllers should call services and should not return JPA entities directly.

## Authentication flow

Firebase Authentication handles email/password sign-up and login in Flutter. Firebase returns an ID token. Flutter sends it to protected Spring endpoints:

    Authorization: Bearer <Firebase-ID-token>

Spring Security verifies the token with Firebase Admin. The verified Firebase UID identifies the caller; identity stores the associated profile and role in PostgreSQL.

Do not add a second password store, JwtService, or backend login/signup endpoints for this design. Firebase issues and signs the ID token; the backend verifies it.

Suggested profile endpoints:

    POST /api/v1/users/me    Create or synchronize profile after Firebase sign-up
    GET  /api/v1/users/me    Read the signed-in user's profile

## Data storage and report flow

PostgreSQL stores structured values such as user attributes, report description, coordinates, status, timestamps, and Firebase object paths. It does not store image bytes or passwords.

Firebase Storage stores image objects. Keep the bucket private and restrict access with Storage rules. A report can reference a path like:

    reports/{firebaseUid}/{reportId}/photo.jpg

Validate image type and size, and have the backend check report ownership when attaching an image path. For direct Flutter-to-Storage upload, create or reserve the report ID first, upload the image, then send its storage path to the API.

Suggested report endpoints (agree on the request/response contract with Flutter):

    POST  /api/v1/reports
    GET   /api/v1/reports
    GET   /api/v1/reports/{reportId}
    POST  /api/v1/reports/{reportId}/media

## Database and configuration

The repository currently has a top-level migrations folder. The conventional Spring Boot Flyway location is src/main/resources/db/migration. When adopting Flyway, review and move existing SQL deliberately, add the Flyway dependency, and avoid maintaining two migration locations.

Keep PostgreSQL and Firebase Admin credentials out of Git. Supply them through environment variables or a deployment secret manager. Never put a Firebase service-account JSON file in Flutter assets or commit it. Use a local/test profile for H2 if desired and PostgreSQL for shared development or production.

## Dependency rules

1. Controllers call feature services, not repositories or Firebase SDKs.
2. Services own use cases and authorization checks.
3. Repositories access PostgreSQL; the Firebase adapter accesses Storage.
4. Reports store object paths, not image bytes or Firebase SDK objects.
5. Keep feature dependencies one-way; avoid circular dependencies.
6. Keep common code limited to genuinely shared infrastructure.
7. Use the same base package, com.cleanops, as CleanOpsApplication.java so Spring component scanning finds the features.

## Suggested implementation order

1. Confirm user roles and the report lifecycle.
2. Finish Firebase token verification and profile endpoints.
3. Define report DTOs and status rules.
4. Implement report persistence and ownership checks.
5. Add image upload/path attachment and Firebase Storage rules.
6. Add AI integration after the report-and-image flow works end to end.
7. Add tests for important success and failure cases.

Keep these boundaries as packages first. Split them into Maven modules only when independent builds or team ownership justify the extra complexity.