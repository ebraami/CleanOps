# Auth Recovery & Alternative Paths — Mobile UI Spec

Figma: https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=604-2
Page: **Auth Recovery & Alternative Paths** in the *Graduation Project* file.

Scope: design only, no code. Mobile only. Extends the 9 Auth screens (`AUTH_UI_SPEC.md`) with password recovery, email verification and the gate / conflict / edge states. Same shell, tokens and components as Screens 01–09.

Sources: `docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml` (auth, users, applications paths) and `frontend/mobile/AUTH_UI_SPEC.md`.

> **Contract status.** The current OpenAPI contract has **no** forgot-password, reset-password or verify-email endpoint, no `emailVerified` field and no maintenance / 503 response. Everything marked **PROPOSED** below is a UI assumption that the backend still has to confirm. Everything not marked PROPOSED is already in the contract (see the audit table at the end).

## Shell

- Mobile frame 390×844, side padding 24, content width 342. Status bar at the top, same as Screens 01–09.
- Recovery and verification screens: back arrow top-left (24×24 at y=56), 88 px round icon circle, Title Bold 26 centered, Subtitle Regular 14 centered (max width 310).
- Gate and edge screens are full-screen templates without the back arrow (no previous step makes sense).
- Login-based states (Session expired banner, Too many attempts) reuse the Login (Screen 02) layout: logo, "Welcome Back", inputs, primary button.
- Every frame is named with its title, exact state and route, e.g. `Auth-Alt / Forgot Password - Error · /auth/forgot-password`.

## Design tokens (shared with Screens 01–09)

| Token | Value |
|---|---|
| Navy (text, headings) | `#0B1F3B` |
| Orange (primary / accent / links) | `#F58220` |
| Screen background | `#FAF8F5` |
| Card / border | `#FFFFFF` / `#E3E7EE` |
| Error / success | `#E5484D` / `#2E9B3E` |
| Amber banner | fill `#FFF4E0`, stroke `#F5A623` |
| Font | Plus Jakarta Sans |
| Screen width / side padding | 390 / 24 |
| Primary button | 342×58, radius 29, white fill, 2 px orange stroke, label SemiBold 18 |
| Secondary button | 342×54, radius 27, 1.5 px `#E3E7EE` stroke, label SemiBold 16 |
| Modal | 326 wide, radius 24, padding 24; modal button 278×50 |
| Input | 342×54, radius 18; focused 2 px orange; error 1.5 px red |
| Banner | 342 wide, radius 16, min height 68; red / amber / green variants |
| Title / Subtitle / Helper | Bold 26 / Regular 14 / Medium 12 |
| Password strength label | Medium 11.5 (same as Register) |

New components introduced here (built from the tokens above):

- **OTP code field** — six boxes 50×58, radius 14, gap 8.4, digits Bold 22. States: active (2 px orange + caret), filled, invalid (1.5 px red with red digits), expired (grey digits).
- **Resend countdown** — caption "Resend code in 0:59" (Medium 13, secondary text); becomes an orange "Resend Code" link when it reaches 0:00.
- **Password strength meter** — four 78×4 segments with 10 px gaps, 8 px below the input, label 8 px below the bar (same geometry as Register); label "Password strength: Weak / Medium / Strong".

---

## 1. Password Recovery

Flow: `/auth/forgot-password` → `/auth/forgot-password/check-email` → `/auth/reset-password/verify-code` → `/auth/reset-password` → `/auth/reset-password/success` → `/login`.
All five routes and all three endpoints below are **PROPOSED**.

### 1.1 Forgot Password — `/auth/forgot-password`

`POST /auth/forgot-password` `{ email }` (PROPOSED). The response is the same whether or not the email exists, so the screen never reveals which emails are registered.

- **Default** — email input, **Send Reset Code** disabled until the email is valid. Footer link **Back to Log In**.
- **Error** — inline helper "Enter a valid email address" (client-side validation, red input border). The button is enabled again once the field is valid.
- **Sending code** — button shows a spinner and "Sending code…"; input stays visible, no other change.
- **Rate limited 429** — amber banner "Too many requests / Please wait 5 minutes and try again." above the input; **Send Reset Code** disabled.

Frames:
- `Auth-Alt / Forgot Password - Default · /auth/forgot-password`
- `Auth-Alt / Forgot Password - Error · /auth/forgot-password`
- `Auth-Alt / Forgot Password - Sending code · /auth/forgot-password`
- `Auth-Alt / Forgot Password - Rate limited 429 · /auth/forgot-password`

### 1.2 Check Your Email — `/auth/forgot-password/check-email`

Confirmation card with the typed email shown read-only (Bold 15) and "The code expires in 10 minutes."

- **Default (resend in 0:59)** — primary **Enter Code**, caption "Resend code in 0:59", link **Use a different email** (returns to 1.1 with the field cleared).
- **Resend available** — countdown finished: "Didn't get the code?" with orange link **Resend Code** (calls `POST /auth/forgot-password` again, PROPOSED).
- **Code resent** — green banner "New code sent / Check your inbox and spam folder." above **Enter Code**; the 60-second countdown restarts.

Frames:
- `Auth-Alt / Check Your Email - Default (resend in 0:59) · /auth/forgot-password/check-email`
- `Auth-Alt / Check Your Email - Resend available · /auth/forgot-password/check-email`
- `Auth-Alt / Check Your Email - Code resent · /auth/forgot-password/check-email`

### 1.3 Verify Reset Code — `/auth/reset-password/verify-code`

`POST /auth/reset-password/verify-code` `{ email, code }` → `{ resetToken }` (PROPOSED). 6 digits, numeric keypad, auto-advance between boxes, paste fills all boxes.

- **Default** — empty boxes, first box active. **Verify Code** disabled. Countdown caption and **Use a different email** below.
- **Filled** — six digits entered, **Verify Code** enabled.
- **Invalid code** — boxes and digits turn red, helper "Invalid code. 2 attempts left." The remaining-attempts number comes from the server (PROPOSED).
- **Expired code** — amber banner "Code expired / This code has expired. Request a new one." Digits greyed, primary button becomes **Send New Code**.

Frames:
- `Auth-Alt / Verify Reset Code - Default · /auth/reset-password/verify-code`
- `Auth-Alt / Verify Reset Code - Filled · /auth/reset-password/verify-code`
- `Auth-Alt / Verify Reset Code - Invalid code · /auth/reset-password/verify-code`
- `Auth-Alt / Verify Reset Code - Expired code · /auth/reset-password/verify-code`

### 1.4 Set New Password — `/auth/reset-password`

`POST /auth/reset-password` `{ resetToken, newPassword }` (PROPOSED). Password rule is the existing one: 8–128 characters. `confirmPassword` is client-side only and never sent. Both fields have the eye toggle.

- **Default** — helper "Use 8–128 characters.", **Update Password** disabled.
- **Strength - Medium** — strength meter and label "Password strength: Medium — add a number or symbol". Button still disabled until the confirmation matches.
- **Passwords do not match** — confirm field in error with "Passwords don't match"; button disabled.
- **Ready (match)** — green helper "Passwords match", button enabled.
- **Updating** — spinner and "Updating…".

Frames:
- `Auth-Alt / Set New Password - Default · /auth/reset-password`
- `Auth-Alt / Set New Password - Strength - Medium · /auth/reset-password`
- `Auth-Alt / Set New Password - Passwords do not match · /auth/reset-password`
- `Auth-Alt / Set New Password - Ready (match) · /auth/reset-password`
- `Auth-Alt / Set New Password - Updating · /auth/reset-password`

### 1.5 Password Updated — `/auth/reset-password/success`

Green check icon, "Password Updated", "Your password has been changed. You've been signed out of all devices." CTA **Back to Log In** → `/login`. Signing out other devices is a PROPOSED backend behavior.

Frame: `Auth-Alt / Password Updated - Success · /auth/reset-password/success`

---

## 2. Email Verification — `/auth/verify-email`

PROPOSED. The contract has no `emailVerified` field on `UserProfile`; the gate assumes a boolean `emailVerified` and two endpoints: `POST /auth/verify-email/resend` and `GET /auth/verify-email?token=…` (opened from the email link, returns 200 or 410 when expired).

- **Pending gate** — blocks the app until verified. Shows the email, "Open the link in that email to activate your account.", primary **Resend Email**, link **Use a different email**, footer **Log Out**.
- **Resend cooldown** — **Resend Email** becomes a disabled "Resend in 0:45"; counts down per second.
- **Email resent** — green banner "Verification email sent / Check your inbox and spam folder." at the top; button returns to the 60-second cooldown.
- **Verified** — green check, "Email Verified", CTA **Continue** → the user's home route.
- **Link expired** — amber clock icon, "Link Expired", primary **Send New Link**, link **Use a different email**, footer **Back to Log In**.

Frames:
- `Auth-Alt / Verify Email - Pending gate · /auth/verify-email`
- `Auth-Alt / Verify Email - Resend cooldown · /auth/verify-email`
- `Auth-Alt / Verify Email - Email resent · /auth/verify-email`
- `Auth-Alt / Verify Email - Verified · /auth/verify-email`
- `Auth-Alt / Verify Email - Link expired · /auth/verify-email`

---

## 3. Gate, Conflict and Edge States

### 3.1 Session Expired

Shown when any protected request returns **401** because the JWT expired. The token is cleared locally.

- **Modal** — over the current screen: clock icon, "Session Expired", "For your security, you were signed out. Please sign in again to continue.", single button **Sign in again** → `/login`. Not dismissible (no Cancel).
- **Banner** — on `/login` after the redirect: amber banner "Session expired / Please sign in again to continue." above the form. The email is pre-filled; the password is empty.

Frames:
- `Auth-Alt / Session Expired (modal) - Modal · /any (401 token expired)`
- `Auth-Alt / Session Expired (banner) - Banner · /login`

### 3.2 Account Suspended / Deactivated vs Application Rejected — `/account-status`

Mapped from the `403` of `POST /auth/login` and from `accountStatus` on `GET /users/me`. Each status has its own copy; all three show **Contact Support** (secondary button) and a **Back to Log In** link.

| `accountStatus` | Screen | Title | Body |
|---|---|---|---|
| `SUSPENDED` | Account Suspended | Account Suspended | "Your account has been suspended. You can't use the app right now." + "If you think this is a mistake, contact support." |
| `DELETED` | Account Deactivated | Account Deactivated | "This account has been deactivated. It can no longer be used." + "To restore access, contact support." |
| `REJECTED` | Application Rejected | Application Rejected | "Your application was not approved by the review team." + a **REASON** card with the reviewer's text |

- On `GET /api/v1/applications/me`, the live backend (`OnboardingController`) already exposes `rejectionReason` for Company Managers.
- Note two live backend edge cases already handled in `AuthController`:
  - **Withdrawn Company Application:** `POST /auth/login` returns `403 APPLICATION_WITHDRAWN` (`"Your company application was withdrawn."`) — render withdrawn copy rather than calling it rejected.
  - **Rejected Staff (`OPERATIONS_MANAGER` / `TEAM_MEMBER`):** `CompanyStaffController` sets `REJECTED` without a `rejectionReason`, so only render the **REASON** card when `rejectionReason` is non-empty.
- **Contact Support** needs a support contact (email or link) from product; the design only fixes the button.
- `PENDING_APPROVAL` is already covered by Screen 07 (Awaiting approval) and is not repeated here.

Frames:
- `Auth-Alt / Account Suspended - Suspended · /account-status`
- `Auth-Alt / Account Deactivated - Deactivated · /account-status`
- `Auth-Alt / Application Rejected - Rejected · /account-status`

### 3.3 Account Conflict — `/register`

Shown when the email typed on a sign-up form already belongs to an account. The text depends on `authProvider` (`GOOGLE` or `LOCAL`) of the existing account.

- **Registered with Google** — "This email is already registered with Google." CTA **Continue with Google**, link **Use a different email**.
- **Registered with Password** — "This email is already registered with a password." CTA **Log In**, links **Forgot Password?** (→ 1.1) and **Use a different email**.

The live backend already returns `409 DUPLICATE_EMAIL` (`"Email is already registered"`) on duplicate signup without exposing `authProvider` (to avoid account-enumeration leaks); `cleanops-api-openapi.yaml` still needs that `409` documented, and returning `authProvider` on `409` remains **PROPOSED** pending security review.

Frames:
- `Auth-Alt / Account Conflict - Registered with Google · /register`
- `Auth-Alt / Account Conflict - Registered with Password · /register`

### 3.4 Too Many Attempts (429) — `/login`

Amber banner "Too many attempts / Try again in 04:32." The countdown ticks every second; the primary button is disabled and reads "Try again in 04:32". At 00:00 the banner disappears and the button returns to **Log In**. Note: the live backend (`AuthController` + `LoginAttemptService`) already returns `429 RATE_LIMIT_EXCEEDED` after 5 failed password attempts (15-min window); `cleanops-api-openapi.yaml` just needs that `429` response added under `/auth/login`.

Frame: `Auth-Alt / Too Many Attempts - 429 cooldown · /login`

### 3.5 Offline / No Internet — `/offline`

Full-screen template: Wi-Fi-off icon, "No Internet Connection", "Check your Wi-Fi or mobile data and try again.", **Try Again** retries the last request. This is a client-side state; it has no API code.

Frame: `Auth-Alt / Offline - No internet · /offline`

### 3.6 Maintenance Mode — `/maintenance`

Full-screen template: wrench icon, "Under Maintenance", "We're making improvements. Please check back soon.", "Expected back: 02:00 AM", secondary button **Check Again**. Triggered by a `503` response (PROPOSED; the contract defines none). The time is an example; it would come from the server.

Frame: `Auth-Alt / Maintenance - Full screen · /maintenance`

---

## Audit against the OpenAPI contract

| Item | Contract | Status |
|---|---|---|
| `POST /auth/login` 401 / 403 | `401` invalid credentials; `403` Account DELETED / REJECTED / SUSPENDED, `APPLICATION_WITHDRAWN`, or staff PENDING_APPROVAL | ✅ used by 3.2 |
| Password length 8–128 | `RegisterRequest.password` min 8, max 128 | ✅ used by 1.4 |
| `UserProfile.authProvider` `LOCAL` / `GOOGLE` | present | ✅ used by 3.3 |
| `accountStatus` PENDING_APPROVAL / ACTIVE / REJECTED / SUSPENDED / DELETED | present | ✅ used by 3.2 |
| Admin rejection reason (AC-05) | live in `GET /api/v1/applications/me` (`rejectionReason`); absent on rejected staff | ✅ / ⚠️ guard null |
| `POST /auth/forgot-password`, `/auth/reset-password/verify-code`, `/auth/reset-password` | not in contract | ❌ PROPOSED |
| `emailVerified`, `/auth/verify-email`, `/auth/verify-email/resend` | not in contract | ❌ PROPOSED |
| 401 on expired JWT (protected paths) | `BearerAuth` is declared; per-path 401 not listed | ⚠️ standard behavior assumed |
| 429 on login | live in `AuthController` (`429 RATE_LIMIT_EXCEEDED`); needs OpenAPI sync | ⚠️ OpenAPI doc sync |
| Duplicate-email response on register | live `409 DUPLICATE_EMAIL` (no `authProvider` leak); `authProvider` hint PROPOSED | ⚠️ security review + OpenAPI sync |
| 503 / maintenance | not in contract | ❌ PROPOSED |

## Notes for implementation

- Email, codes, error codes and endpoints are shown in English exactly as the backend returns them.
- All durations in the designs (60 s resend, 10 min code lifetime, 5 min rate-limit wait, 2 attempts left, 04:32 cooldown, 02:00 AM maintenance end) are illustrative values; the server decides the real ones.
- Disabled buttons use the same disabled style as the existing Auth screens (washed-out label and stroke).
- Recovery and verification routes are new; if the team prefers different paths, only the frame names and this document need to change.
