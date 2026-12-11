# CleanOps Mobile — Auth UI Spec (Sprint 1)

Scope: Mobile Authentication, 3-Track Registration, Pending Gates, Citizen Soft-Delete. Admin Web excluded.
Sources of truth: `cleanops-api-openapi.yaml`, `Seq3_Company_Onboarding_and_Setup_Bootstrap.pdf`, `Seq4_Auth_SoftDelete_and_DualTrack_Tickets.pdf`, `Flutter_Navigation_and_Screen_API_Mapping.pdf`.
Not used: legacy FIELD_CONTRACT.md, keys `name`, `companyCode`, `serviceArea`, role `OPERATOR`.

**Figma (Graduation Project, page "CleanOps Screens"):** https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=0-1&t=sWjQBCbOTiQ17WDX-1

Page layout, top to bottom: 00 App Intro (Splash + Onboarding 1–3) · 01 `/splash` · 02 `/login` · 03 `/register-role` · 04 `/register/citizen` · 05 `/register/staff` · 06 `/register/company` · 07 `/onboarding/pending-company` · 08 `/onboarding/pending-staff` · 09 `/citizen/profile` (+ delete). Sections 01–09 contain the Light screens with all their states. Component variants (Input, Primary Button, Modals) are on page "Components (Auth)". Earlier superseded screens are kept on page "Archive (old)".
Prototype flow starts: Full App Flow, Auth Flow — Light, Profile — Citizen / Staff.
Wiring: Onboarding 3 → `/login` · Log In / Continue with Google / Citizen Create Account / Sign up with Google → `/citizen/profile` (stand-in for the role home, which is outside the 9 screens) · the 409 banner action "Try another invite code" stays on `/register/staff` · the rest follows section 2 below.

---

## 1. Design tokens (Light)

| Token | Value |
|---|---|
| Navy (primary text / brand) | `#0B1F3B` |
| Action Orange (CTA border, links, focus) | `#F58220` |
| Background (ceramic) | `#FAF8F5` |
| Card | `#FFFFFF` |
| Field border | `#E3E7EE` |
| Text secondary | `#4B5563` |
| Error | `#E5484D` |
| Success | `#2E9B3E` |
| Amber banner | fill `#FFF4E0`, stroke `#F5A623`, title `#7A4A00` |

> The brief mentions `#EA580C`; the project's existing screens use `#F58220`. `#F58220` is used for consistency — to be confirmed with the team.

Font: **Plus Jakarta Sans**.

| Element | Spec |
|---|---|
| Screen title (H1) | Bold 26 |
| Subtitle / explanation | Regular 14 |
| Input text / placeholder | Regular 14 |
| Helper & error text | Medium 12 |
| Section label | SemiBold 11.5, letter-spacing 0.6 |
| Badge | Bold 11 |
| Primary button | 342×58, radius 29, white fill, border 2 px `#F58220`, orange glow, label SemiBold 18 |
| Secondary button (Log Out, Withdraw, Google) | 342×54, radius 27, border 1.5 px `#E3E7EE` (Withdraw: error red), soft shadow, label SemiBold 16 |
| Modal buttons | 278×50, radius 25, label SemiBold 16 (destructive fill `#E5484D`; cancel = 1.5 px outline) |
| Input | 342×54 (description 110, stepper 68), radius 18, border 1 px; focused 2 px orange; error 1.5 px red |
| Role card / role toggle | 342×128 radius 20 / 165×108 radius 16 |
| Banner | 342 wide, radius 16, height 68–92 by content |
| Modal | 326 wide, radius 24, padding 24 |

Geometry: screen 390×844 · side padding 24 · content width 342 · status badge pill padding 10×4, radius 12.

Component states covered: **Input** — Default, Focused, Validation Error, Disabled · **Primary button** — Default, Disabled Submit, Loading · **Modals** (Withdraw Application, Delete My Account) — Default, Loading.

Layer naming: `Input/<apiKey>`, `Button/<label>`, `Badge/…`, `Banner/…`, `Helper (<key> error)`, `Role toggle/<ROLE>`, `Stepper/<key>`, `Modal/…`.

## 2. Screens

### 01 `/splash`
Brand mark + ring loader + "Checking your session…". Calls `GET /users/me` with the saved JWT. Routes: no/invalid token → `/login`; `PENDING_APPROVAL` → pending gate (COMPANY_MANAGER → `/onboarding/pending-company`, staff → `/onboarding/pending-staff`); `ACTIVE` → role home.

### 02 `/login`
`POST /auth/login` `{ email, password }` · `POST /auth/google` `{ idToken }` (idToken minLength 20; Citizens only, caption shown).

| Key | Rule |
|---|---|
| `email` | required, valid email |
| `password` | 8–128, eye toggle |

States: Default, Focused, Validation error, Loading, **401** "Invalid email or password", **403** Account Suspended / Application Rejected / Awaiting Company Approval, **429** "Too many attempts. Please wait 1 minute."
Link: "Create an Account" → `/register-role`.

### 03 `/register-role`
Three icon cards (no dropdown): Citizen → `/register/citizen` · Company Staff (OPERATIONS_MANAGER or TEAM_MEMBER via invite code) → `/register/staff` · Cleaning Company (new company + manager account, requires approval) → `/register/company`.

### 04 `/register/citizen` — `POST /auth/register/citizen`
`fullName` 2–150 · `email` valid · `password` 8–128 (eye toggle, strength bar = UI only) · `confirmPassword` (client-side only, never sent) · `phone` optional ≤30. "Or sign up with Google" → `POST /auth/google`. Success → `/citizen/home`.
States: Default (submit disabled), Focused, Validation error, Filled (enabled), Loading.

### 05 `/register/staff` — `POST /auth/register/staff`
Step A `inviteCode` (uppercase, 4–32) with live badge (`GET /auth/invite-code/validate?code=`, rate-limit 5/min → 429): Checking… · Valid Code — Slots Available · Invalid Code · Capacity Full · 429. Submit stays disabled until the code is valid.
Step B `targetRole` toggle cards `OPERATIONS_MANAGER` | `TEAM_MEMBER`; `fullName`, `email`, `password`, `confirmPassword`, `phone` optional.
Responses:
- `201` (`PENDING_APPROVAL`) → `/onboarding/pending-staff`.
- **`409 CAPACITY_EXCEEDED`** → signup is rejected and rolled back (no user account and no JWT exist), so there is no status screen to go to. The user stays on `/register/staff`; an error banner ("Capacity exceeded — No free slot is left for this role. Your request was not added.") shows the action **"Try another invite code"**, which returns to the screen's initial state (code field empty) so another code or role can be entered.
10 states (see Figma section 05).

### 06 `/register/company` — `POST /auth/register/company-application`
Manager: `fullName`, `email`, `password` (min 8), `confirmPassword` (UI), `phone` optional.
Company: `companyName` ≤180 · `regionName` ≤120 · `contactEmail` · `contactPhone` ≤30 opt · `headquartersAddress` ≤255 opt · `registrationNo` ≤100 opt · `description` opt multiline · `maxOpsManagers` stepper ≥1 · `maxTeamMembers` stepper ≥1.
Response returns a restricted JWT (only `/applications/me`, `/applications/me/withdraw`) → `/onboarding/pending-company`.

### 07 `/onboarding/pending-company`
`GET /applications/me` → `companyName`, `regionName`, `submittedAt`, status badge `PENDING | REJECTED`, `rejectionReason`.
CTAs: Refresh Status · Withdraw Application (PENDING only) → confirm modal → `POST /applications/me/withdraw` · Log Out.
States: PENDING, refreshing, REJECTED (+reason), Withdraw modal, Withdraw modal loading.

### 08 `/onboarding/pending-staff`
Icon + "Awaiting Company Manager approval". Check Status → `GET /users/me` (still pending → toast "Still awaiting approval. Check again later."). Log Out.

### 09 `/citizen/profile` + shared staff profile
`PATCH /users/me` `{ fullName, phone }`. Read-only: `email`, `role`, `accountStatus`, `authProvider`. Save Changes (disabled until edited) · Log Out.
Citizen only: **Delete My Account** → destructive modal → `DELETE /users/me` → `204`. PII (`fullName`, `email`, `phone`, `google_id`) anonymized to "Deleted User"; report statistics preserved. Clear JWT → `/login`. (The old JWT afterwards returns 403.)
States: Default, Edited, Validation error, Saving, Delete modal, Delete loading, Staff variant (no Delete).

## 3. Enums
Roles: `CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER`, `PLATFORM_ADMIN`.
Account status: `PENDING_APPROVAL`, `ACTIVE`, `REJECTED`, `SUSPENDED`, `DELETED`.
AuthResponse: `accessToken`, `tokenType`, `expiresInSeconds`, `user`.

## 4. Audit against `cleanops-api-openapi.yaml`

| Screen | Endpoint | Request keys (yaml) | Match |
|---|---|---|---|
| login | `POST /auth/login` | email, password (8–128) | ✅ |
| login / citizen | `POST /auth/google` | idToken (min 20) | ✅ (not exposed as a field) |
| citizen | `POST /auth/register/citizen` → 201 | fullName 2–150, email, password 8–128, phone ≤30 | ✅ |
| staff | `GET /auth/invite-code/validate?code=` → 200 / 429 | code | ✅ (response shape not in yaml) |
| staff | `POST /auth/register/staff` → 201 / 409 | inviteCode 4–32, targetRole, fullName, email, password, phone | ✅ |
| company | `POST /auth/register/company-application` → 201 | fullName, email, password (min 8), phone, companyName ≤180, regionName ≤120, headquartersAddress ≤255, description, registrationNo ≤100, contactEmail, contactPhone ≤30, maxOpsManagers ≥1, maxTeamMembers ≥1 | ✅ |
| pending-company | `GET /applications/me`, `POST /applications/me/withdraw` (200) | — | ⚠ DTO being added to yaml (Team Leader) |
| pending-staff / splash | `GET /users/me` | — | ✅ |
| profile | `PATCH /users/me`, `DELETE /users/me` → 204 | fullName, phone | ⚠ PATCH body being added to yaml (Team Leader) |

Read-only profile fields come from `UserProfile`: email, role, accountStatus, authProvider. ProblemDetail errors carry `code` (e.g. `CAPACITY_EXCEEDED`) and optional `fieldErrors`.
Legacy-key check on the Figma screens: zero occurrences of `companyCode`, `serviceArea`, `OPERATOR`, `Input/name`.
UI-only fields (never sent): `confirmPassword`, password strength bar.

## 5. Team Leader decisions
- Brand orange: `#F58220` confirmed for Mobile.
- Forgot Password and the Google account picker: excluded from these 9 screens (kept on the "Archive (old)" page).
- OpenAPI DTOs being added explicitly to `cleanops-api-openapi.yaml`: `invite-code/validate`, `GET /applications/me`, `PATCH /users/me`, the 429 / 201 / 403 codes, and `CompanyApplicationRequest.fullName` 2–150 (the UI already applies 2–150 on all three tracks).
- 409 `CAPACITY_EXCEEDED` on `/register/staff`: no pending screen; user stays on the form (see screen 05).
- Dev Mode needs sign-in, so token values are also shown visibly on page "Components (Auth)" → card "Design Tokens — Light" (colors, typography, geometry).
