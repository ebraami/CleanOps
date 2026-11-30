# CleanOps Backend Architecture

This guide describes the intended backend structure for CleanOps. The backend owns sign-up and login. Firebase is used only to store image files.

## Architecture style

Use a modular monolith: one Spring Boot application and one deployment, organized into clear feature packages. These packages are code boundaries inside one Maven project; they are not separate Maven modules or microservices.

The current repository still contains Firebase-token authentication code. This guide describes the target design after replacing that authentication flow with backend-managed authentication.

## Proposed Java package structure

    backend/
    ├── pom.xml
    ├── migrations/
    │   └── 01_init_users.sql
    └── src/
        ├── main/
        │   ├── java/com/cleanops/
        │   │   ├── CleanOpsApplication.java
        │   │   ├── auth/
        │   │   │   ├── controller/AuthController.java
        │   │   │   ├── service/AuthService.java
        │   │   │   └── dto/
        │   │   │       ├── request/
        │   │   │       │   ├── SignupRequest.java
        │   │   │       │   └── LoginRequest.java
        │   │   │       └── response/
        │   │   │           ├── AuthResponse.java
        │   │   │           ├── UserResponse.java
        │   │   │           └── ErrorResponse.java
        │   │   ├── user/
        │   │   │   ├── entity/
        │   │   │   │   ├── User.java
        │   │   │   │   └── UserRole.java
        │   │   │   └── repository/UserRepository.java
        │   │   ├── security/
        │   │   │   ├── SecurityConfig.java
        │   │   │   ├── JwtService.java
        │   │   │   └── JwtAuthenticationFilter.java
        │   │   ├── exception/
        │   │   │   ├── GlobalExceptionHandler.java
        │   │   │   └── DuplicateResourceException.java
        │   │   └── media/                  # Firebase Storage integration only
        │   └── resources/
        │       └── application.properties
        └── test/
            └── java/com/cleanops/

Create folders when their first real class is ready. Do not add empty placeholder folders.

## Responsibility of each package

- auth/controller: HTTP endpoints for sign-up and login.
- auth/service: validates credentials, creates user accounts, checks login credentials, and requests JWT creation.
- auth/dto: request and response formats. Do not expose the JPA entity directly.
- user/entity: PostgreSQL user record and role.
- user/repository: database queries for users, including lookup by normalized email.
- security: BCrypt password encoder configuration, JWT creation/validation, and route rules.
- exception: consistent JSON errors for invalid input, duplicate email, and invalid credentials.
- media: Firebase Storage client code for image files; it does not authenticate application users.
- resources: Spring configuration. Keep secrets out of source control.
- test: tests for auth services, controllers, and security.

## Sign-up and login API contract

### Sign-up

    POST /api/v1/auth/signup
    Content-Type: application/json

Request:

    {
      "name": "User Name",
      "email": "user@example.com",
      "password": "a-strong-password"
    }

On success, return HTTP 201 Created with an AuthResponse containing an access token and the public user fields.

### Login

    POST /api/v1/auth/login
    Content-Type: application/json

Request:

    {
      "email": "user@example.com",
      "password": "a-strong-password"
    }

On success, return HTTP 200 OK with the same AuthResponse shape as sign-up.

Example success response:

    {
      "accessToken": "signed-jwt",
      "tokenType": "Bearer",
      "expiresIn": 3600,
      "user": {
        "id": "user-uuid",
        "name": "User Name",
        "email": "user@example.com",
        "role": "CITIZEN"
      }
    }

Expected errors: HTTP 400 for invalid fields, HTTP 409 when the email is already registered, and HTTP 401 for invalid login credentials. Use a generic login error so the response does not reveal whether an email exists.

## Authentication flow

1. Flutter sends sign-up or login JSON to Spring Boot over HTTPS.
2. For sign-up, Spring validates the request, normalizes the email, hashes the password with BCrypt, and stores the user in PostgreSQL.
3. For login, Spring loads the user by email and compares the submitted password with the stored password hash using Spring Security's PasswordEncoder.
4. Spring issues a short-lived signed JWT. Flutter stores it using platform-appropriate secure storage and sends it on later protected API requests:

       Authorization: Bearer <access-token>

5. Spring Security validates the JWT signature and expiry before allowing protected requests.

Never store or log plaintext passwords. Never put the JWT signing secret in Git; load it from an environment variable. Do not accept a role from the sign-up request; assign the default role on the server.

## Data ownership

PostgreSQL stores the user ID, name, normalized unique email, password hash, role, and creation time. Store only the password hash, never the original password.

Firebase Storage stores image objects only. If the backend accepts image uploads, it authenticates the caller with the backend JWT and writes the object using server-side Firebase credentials. Do not allow unauthenticated public writes to the bucket. The Java sign-up/login flow does not use Firebase Authentication.

## Database migration note

The current users migration contains a Firebase UID column. The backend-managed account design needs a password_hash column and no longer identifies users by Firebase UID. Update the schema through a reviewed migration before running the new sign-up/login code against PostgreSQL. Do not silently rely on an old database schema.

## Dependency rules

1. Controllers call services; they do not contain business logic or call repositories directly.
2. AuthService uses UserRepository and PasswordEncoder; JwtService handles token creation.
3. Security validates the backend-issued JWT, not a Firebase ID token.
4. User roles are assigned and checked by the backend.
5. Keep this as one deployable Spring Boot application while the team is small; split Maven modules only when there is a concrete need.

## Implementation order

1. Add a password hash field and a database migration.
2. Add sign-up and login request/response DTOs.
3. Implement BCrypt hashing and credential verification in AuthService.
4. Add JWT issuance and JWT validation in Spring Security.
5. Expose the two public auth routes and return consistent errors.
6. Connect Flutter to these request and response contracts.
