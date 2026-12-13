# CleanOps Backend Architecture

This document defines how the `backend/` project is organized: folders, packages, layers and rules. It follows the CleanOps component diagram, the ERD and the decisions made for the graduation project.

---

## 1. Summary

| Item | Decision |
|---|---|
| Style | **Modular monolith**: one deployable Spring Boot application, split into feature modules |
| Language and framework | **Java 25** (latest LTS) and **Spring Boot 4.2.0** (Spring Framework 7) |
| Database | PostgreSQL 16, UUID primary keys, migrations with Flyway |
| API | REST under `/api/v1`, JSON, errors as RFC 7807 `ProblemDetail` |
| Authentication | Stateless JWT (60 minutes) and BCrypt password hashing. Login by email and password, Google, or staff ID and password |
| Photos | The mobile app sends the photo to the backend. The backend stores it in **Firebase Storage** and keeps the returned URL |
| AI | Separate **AI Classification Service** (FastAPI, YOLOv8). The backend calls it over HTTPS with the photo URL |
| Clients | One Flutter mobile app for all roles. The backend checks the role on every request |

### Versions
- **Java 25** is the newest long-term support release. Spring Boot 4.2 supports Java 17 up to 27, so 25 is well inside the supported range.
- **Spring Boot 4.2.0** is the newest version listed in the official documentation at the time of writing. If it is not yet a stable release when you start, use the newest stable 4.x version.
- Generate the project with [Spring Initializr](https://start.spring.io) so the `pom.xml` uses the correct starter names for Spring Boot 4. Starters were reorganized in Spring Boot 4, so do not copy dependency names from older projects.
- Before adding a library (JWT library, Firebase Admin SDK, Google API client, Flyway, Testcontainers), check that its version supports Spring Boot 4 and Java 25.
- Use the same JDK version in development, in the `Dockerfile` and on the server.

### Why a modular monolith
- One application is easier to build, test and deploy for a graduation project than several services.
- Each feature is still isolated in its own package, so the code stays organized and a module can be extracted later.
- The nine backend components of the component diagram map directly to packages (section 5).

---

## 2. Entity names: ERD to code

| ERD name | Java entity | Table |
|---|---|---|
| User | `User` | `users` |
| Application | `CompanyApplication` | `company_applications` |
| Company | `Company` | `companies` |
| Team | `Team` | `teams` |
| Area | `Area` | `areas` |
| Location | `Location` | `locations` |
| Report | `WasteReport` | `waste_reports` |
| Image | `ReportImage` | `report_images` |
| Category | `WasteCategory` | `waste_categories` |
| Assignment | `Assignment` | `assignments` |
| Proof | `CleanupProof` | `cleanup_proofs` |
| Ticket | `Ticket` | `tickets` |
| Account request (new, not yet in the ERD) | `StaffAccountRequest` | `staff_account_requests` |

---

## 3. Architecture rules

### Layers inside every module
```
controller  ->  service  ->  repository  ->  database
    |              |
    dto          entity
```

| Layer | Responsibility | Must not |
|---|---|---|
| `controller` | Receives HTTP requests, validates input, calls one service, returns DTOs | Contain business logic or call repositories |
| `service` | Business rules, transactions, permission checks on data | Return entities to controllers or build HTTP responses |
| `repository` | Database access (Spring Data JPA) | Contain business rules |
| `entity` | JPA classes mapped to tables | Be exposed in API responses |
| `dto` | Request and response objects | Contain logic |

### Rules between modules
1. A module calls another module **only through its `service` classes**, never through its repositories or entities' internals.
2. Dependencies point in one direction and never form a cycle.
3. `common` and `security` may be used by every module. They depend on none.
4. `dashboard` is the one exception. It may read data with its own read-only queries, because it only calculates statistics.

Allowed dependencies (they follow the arrows of the component diagram):

```
auth ---------> user, security
company ------> user
organization -> company
report -------> organization, classification, storage
classification  (depends on nothing but common)
assignment ---> report, organization
proof --------> assignment, storage
ticket -------> report
dashboard ----> (read-only queries)
```

---

## 4. Folder structure

```
backend/
├── pom.xml
├── Dockerfile
├── docker-compose.yml              # local PostgreSQL (and the AI service for development)
├── .env.example                    # variable names only, no real secrets
├── .gitignore                      # includes .env and the Firebase service account JSON
├── README.md
└── src/
    ├── main/
    │   ├── java/com/cleanops/
    │   │   ├── CleanOpsApplication.java
    │   │   │
    │   │   ├── common/                         # shared by every module
    │   │   │   ├── config/                     # OpenApiConfig, CorsConfig, JacksonConfig,
    │   │   │   │                               # RestClientConfig, SchedulingConfig
    │   │   │   ├── entity/                     # BaseEntity (id UUID, createdAt, updatedAt)
    │   │   │   ├── exception/                  # GlobalExceptionHandler, ResourceNotFoundException,
    │   │   │   │                               # BusinessRuleException, ForbiddenActionException
    │   │   │   ├── dto/                        # PageResponse
    │   │   │   ├── mail/                       # EmailService (verification, password reset)
    │   │   │   └── util/                       # CredentialGenerator, GeoUtils
    │   │   │
    │   │   ├── security/                       # cross-cutting security
    │   │   │   ├── SecurityConfig.java
    │   │   │   ├── JwtService.java
    │   │   │   ├── JwtAuthenticationFilter.java
    │   │   │   ├── AuthenticatedUser.java      # id, role, companyId, teamId from the token
    │   │   │   └── CurrentUser.java            # helper to read the logged-in user
    │   │   │
    │   │   ├── auth/                           # component: Authentication
    │   │   │   ├── controller/                 # AuthController
    │   │   │   ├── service/                    # AuthService, GoogleTokenVerifier,
    │   │   │   │                               # VerificationService, PasswordResetService
    │   │   │   └── dto/                        # LoginRequest, GoogleLoginRequest, RegisterRequest,
    │   │   │                                   # TokenResponse, ChangePasswordRequest
    │   │   │
    │   │   ├── user/                           # component: Account and Company (users and profile)
    │   │   │   ├── controller/                 # UserController
    │   │   │   ├── service/                    # UserService
    │   │   │   ├── repository/                 # UserRepository
    │   │   │   ├── entity/                     # User
    │   │   │   ├── dto/                        # UserResponse, UpdateProfileRequest
    │   │   │   ├── Role.java                   # ADMIN, CITIZEN, COMPANY_MANAGER,
    │   │   │   │                               # OPERATIONS_MANAGER, TEAM_MEMBER
    │   │   │   └── AuthProvider.java           # LOCAL, GOOGLE
    │   │   │
    │   │   ├── company/                        # component: Account and Company
    │   │   │   ├── controller/                 # CompanyController, CompanyApplicationController,
    │   │   │   │                               # AdminApplicationController, StaffAccountRequestController
    │   │   │   ├── service/                    # CompanyService, CompanyApplicationService,
    │   │   │   │                               # StaffAccountService
    │   │   │   ├── repository/                 # CompanyRepository, CompanyApplicationRepository,
    │   │   │   │                               # StaffAccountRequestRepository
    │   │   │   ├── entity/                     # Company, CompanyApplication, StaffAccountRequest
    │   │   │   ├── dto/
    │   │   │   ├── ApplicationStatus.java      # PENDING, APPROVED, REJECTED
    │   │   │   └── RequestStatus.java
    │   │   │
    │   │   ├── organization/                   # component: Team and Area
    │   │   │   ├── controller/                 # TeamController, AreaController
    │   │   │   ├── service/                    # TeamService, AreaService, GeoRoutingService
    │   │   │   ├── repository/                 # TeamRepository, AreaRepository, LocationRepository
    │   │   │   ├── entity/                     # Team, Area, Location
    │   │   │   └── dto/
    │   │   │
    │   │   ├── report/                         # component: Report Management
    │   │   │   ├── controller/                 # ReportController
    │   │   │   ├── service/                    # ReportService
    │   │   │   ├── repository/                 # ReportRepository, ReportImageRepository
    │   │   │   ├── entity/                     # WasteReport, ReportImage
    │   │   │   ├── dto/                        # CreateReportRequest, ReportResponse
    │   │   │   └── ReportStatus.java           # follow the state machine in your LLD
    │   │   │
    │   │   ├── classification/                 # component: AI Classification (client side)
    │   │   │   ├── controller/                 # CategoryController (admin manages categories)
    │   │   │   ├── service/                    # ClassificationService, AiClassificationClient,
    │   │   │   │                               # AiBackfillJob (@Scheduled)
    │   │   │   ├── repository/                 # WasteCategoryRepository
    │   │   │   ├── entity/                     # WasteCategory
    │   │   │   └── dto/                        # ClassificationResult (category, severityScore)
    │   │   │
    │   │   ├── storage/                        # photo storage (Firebase)
    │   │   │   ├── FirebaseConfig.java
    │   │   │   └── FirebaseStorageService.java # upload(file) -> URL, delete(url)
    │   │   │
    │   │   ├── assignment/                     # component: Assignment
    │   │   │   ├── controller/                 # AssignmentController
    │   │   │   ├── service/                    # AssignmentService
    │   │   │   ├── repository/                 # AssignmentRepository
    │   │   │   ├── entity/                     # Assignment
    │   │   │   ├── dto/
    │   │   │   └── AssignmentStatus.java
    │   │   │
    │   │   ├── proof/                          # component: Proof Management
    │   │   │   ├── controller/                 # ProofController
    │   │   │   ├── service/                    # ProofService
    │   │   │   ├── repository/                 # CleanupProofRepository
    │   │   │   ├── entity/                     # CleanupProof
    │   │   │   ├── dto/
    │   │   │   └── ReviewStatus.java           # PENDING, APPROVED, REJECTED
    │   │   │
    │   │   ├── ticket/                         # component: Ticket Management
    │   │   │   ├── controller/                 # TicketController
    │   │   │   ├── service/                    # TicketService
    │   │   │   ├── repository/                 # TicketRepository
    │   │   │   ├── entity/                     # Ticket
    │   │   │   ├── dto/
    │   │   │   └── TicketStatus.java           # OPEN, IN_REVIEW, CLOSED
    │   │   │
    │   │   └── dashboard/                      # component: Dashboard and Statistics
    │   │       ├── controller/                 # DashboardController
    │   │       ├── service/                    # StatisticsService
    │   │       ├── repository/                 # StatisticsRepository (read-only queries)
    │   │       └── dto/                        # CitizenStats, OperationsStats, AdminStats
    │   │
    │   └── resources/
    │       ├── application.yml                 # shared settings
    │       ├── application-dev.yml             # local settings
    │       ├── application-prod.yml            # deployment settings (values from environment)
    │       └── db/
    │           ├── migration/                  # Flyway runs these in order
    │           │   ├── V1__create_schema.sql
    │           │   └── V2__seed_categories_and_admin.sql
    │           └── scripts/
    │               └── verify_schema.sql       # manual check, not run automatically
    │
    └── test/
        ├── java/com/cleanops/
        │   ├── auth/                           # mirrors the main packages
        │   ├── report/
        │   ├── assignment/
        │   ├── proof/
        │   └── integration/                    # full flows with Testcontainers (PostgreSQL)
        └── resources/
            └── application-test.yml
```

---

## 5. Module guide

| Package | Component diagram | ERD entities | Main responsibility | Endpoint group (suggested) |
|---|---|---|---|---|
| `auth` | Authentication | User | Email, Google and staff ID login. Sign-up, verification, password reset | `/auth/**` |
| `user` | Account and Company | User | Profile, edit profile, delete account | `/users/**` |
| `company` | Account and Company | Application, Company, Account request | Company applications, admin approval, company data, staff account requests | `/company-applications/**`, `/companies/**`, `/staff-account-requests/**` |
| `organization` | Team and Area | Team, Area, Location | Teams, areas, locations, and matching a report's location to an area and team | `/teams/**`, `/areas/**` |
| `report` | Report Management | Report, Image | Create, view, edit and delete reports, and their status | `/reports/**` |
| `classification` | AI Classification | Category | Calls the AI service and saves the category and severity score | `/categories/**` |
| `storage` | Firebase Storage | none | Uploads photos and returns URLs | none (internal) |
| `assignment` | Assignment | Assignment | Sends a report to a team, cancel and re-route | `/assignments/**` |
| `proof` | Proof Management | Proof | Team member submits proof, operations manager approves or rejects it | `/proofs/**` |
| `ticket` | Ticket Management | Ticket | Citizens and team members send tickets, operations managers review them | `/tickets/**` |
| `dashboard` | Dashboard and Statistics | none | Statistics per role, calculated from PostgreSQL | `/dashboard/**` |

---

## 6. Naming and coding conventions

| Item | Convention | Example |
|---|---|---|
| Packages | lowercase, singular, by feature | `com.cleanops.report` |
| Entity | Noun, no suffix | `WasteReport` |
| DTO | Purpose and `Request` or `Response` | `CreateReportRequest` |
| Service | `<Feature>Service` | `ReportService` |
| Controller | `<Feature>Controller` | `ReportController` |
| Repository | `<Entity>Repository` | `ReportRepository` |
| Table | plural snake case | `waste_reports` |
| Column | snake case | `created_at` |
| Enum values | UPPER_SNAKE_CASE | `PENDING_AI` |
| Endpoints | plural nouns, lowercase | `GET /api/v1/reports/{id}` |
| Roles in code | `ROLE_` prefix added by Spring | `hasRole('OPERATIONS_MANAGER')` |

Other conventions:
- Controllers accept and return **DTOs only**.
- Services are annotated with `@Transactional` where they change data.
- Use `@PreAuthorize` on controller methods for role checks. Check **ownership** in the service, for example "a citizen can edit only their own report".
- Never log passwords, tokens or full photo URLs.

---

## 7. Cross-cutting concerns

### Security
- **Filter chain:** `JwtAuthenticationFilter` reads the token, loads the user and stores an `AuthenticatedUser`.
- **Token contents:** user id in `sub`, plus `role`, `companyId` and `teamId`.
- **Roles:** `ADMIN`, `CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER`.
- **Staff accounts:** created with a temporary password and `must_change_password = true`. Staff cannot sign up themselves.
- **Passwords:** hashed with BCrypt. Never stored in plain text or returned by the API.
- **Pending companies:** a company manager whose application is not approved yet cannot use company features.
- **Google login:** the app sends the Google ID token. `GoogleTokenVerifier` checks it, then finds or creates the user (`auth_provider = GOOGLE`).

### Error handling
`GlobalExceptionHandler` converts exceptions into RFC 7807 `ProblemDetail` responses (`type`, `title`, `status`, `detail`, `instance`, `code`, `timestamp`, `fieldErrors`).

| Exception | HTTP status |
|---|---|
| `ResourceNotFoundException` | 404 |
| `BusinessRuleException` | 409 or 422 |
| `ForbiddenActionException` | 403 |
| Validation errors | 400 |
| Unauthenticated | 401 |

### Photo storage
- `FirebaseStorageService` is the only class that talks to Firebase Storage.
- Report and proof photos both use it. PostgreSQL keeps only the returned URL.
- The Firebase service account key is read from an environment variable or a secret file that is **not** committed.

### AI integration
- `AiClassificationClient` sends the photo URL (and location, if needed) to the AI service and receives a category and severity score.
- If the AI is slow or down, the report is saved with status `PENDING_AI` and `AiBackfillJob` retries it later.
- Timeouts and retries are configured in `application.yml`. Use the values from your LLD.

### Dashboard
Statistics are calculated by queries on PostgreSQL. No statistics table exists.

### Configuration
Secrets (database password, JWT secret, Firebase key, AI service URL) come from environment variables. `.env.example` lists the names only.

---

## 8. Example flow: a citizen submits a report

1. The mobile app sends `POST /api/v1/reports` with the details, location and photo.
2. `JwtAuthenticationFilter` verifies the token. `@PreAuthorize` allows only `CITIZEN`.
3. `ReportController` validates the request and calls `ReportService`.
4. `ReportService`:
   1. asks `FirebaseStorageService` to upload the photo and receives a URL,
   2. asks `GeoRoutingService` (in `organization`) for the area that contains the location,
   3. asks `ClassificationService` for the category and severity score (or sets `PENDING_AI` if the AI is unavailable),
   4. saves `WasteReport`, `ReportImage` and `Location`.
5. The controller returns a `ReportResponse` DTO with status 201.

Later steps:
- `AssignmentService` sends the report to the area's team.
- A team member submits a `CleanupProof` through `ProofService`, which stores the photo through `FirebaseStorageService`.
- The operations manager approves or rejects the proof, and the report and assignment statuses are updated.

---

## 9. Database and migrations

- Migrations live in `src/main/resources/db/migration` and run automatically with Flyway.
- Name them `V<number>__<description>.sql`. Never edit a migration that has already been applied. Add a new one.
- `V1__create_schema.sql` creates the tables. `V2__seed_categories_and_admin.sql` adds the waste categories and the first admin account.
- `verify_schema.sql` is a manual check under `db/scripts/`.
- Use `spring.jpa.hibernate.ddl-auto=validate` so Hibernate checks the schema but never changes it.

---

## 10. Testing

| Test type | Where | Tools |
|---|---|---|
| Unit tests for services | `src/test/java/com/cleanops/<module>` | JUnit 5, Mockito |
| Controller tests | same packages | `@WebMvcTest`, MockMvc |
| Integration tests (repositories and full flows) | `integration/` | `@SpringBootTest`, Testcontainers (PostgreSQL) |

Mock `FirebaseStorageService` and `AiClassificationClient` in tests so no real external services are called.

---

## 11. Suggested build order

1. Project setup: `pom.xml`, Flyway, `common`, `security`, error handling.
2. `user` and `auth` (email login, then Google login and staff ID login).
3. `company`: applications, admin approval, staff account requests and generation.
4. `organization`: teams, areas, locations, and `GeoRoutingService`.
5. `storage` and `classification` (the AI client).
6. `report`.
7. `assignment`.
8. `proof`.
9. `ticket`.
10. `dashboard`.
11. Integration tests, then the optional rate limiting.

Complete one module with its tests before starting the next, and follow the dependency order in section 3.

---

## 12. Design decisions and assumptions

Confirm these with your team. Items 4, 5 and 9 also affect the ERD.

| # | Topic | Decision in this document | Alternative |
|---|---|---|---|
| 1 | Admin client | Admin uses the same mobile app as every other role | A separate admin web app (then add CORS and web security settings) |
| 2 | Photo upload | The mobile app sends the photo to the backend, which stores it in Firebase | The app uploads directly to Firebase using a backend-issued grant |
| 3 | Staff accounts | Created automatically from the company manager's request, with an ID and temporary password | Invite codes |
| 4 | Report image | Separate `ReportImage` entity, as in the ERD | A single `image_url` column on the report |
| 5 | Report category | Can be empty while the status is `PENDING_AI`. In the ERD, make the Report side of Report–Category single | Reject the report if the AI is down |
| 6 | Google sign-in | Available for citizens and company managers | Citizens only |
| 7 | Audit log | Not included | Add an `AuditLog` entity and table |
| 8 | Account deletion | Soft delete with personal data removed | Hard delete |
| 9 | Staff account request | New `StaffAccountRequest` entity | Handle it through the application flow without a table |
| 10 | Notifications | Not included | Add a notification module (for example Firebase Cloud Messaging) |
