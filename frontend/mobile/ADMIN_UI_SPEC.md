# Platform Admin — Web Console UI Spec (Screens 29–32)

Figma: https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=523-2
Page: **Admin Web Console (Screens 29-32)** in the *Graduation Project* file.

Role: `PLATFORM_ADMIN`. Desktop web only (1440×900), a dedicated Flutter Web app isolated from the mobile app (LLD #17, Role 5 Admin Web). The Platform Admin reviews company applications, provisions approved companies, manages the 5 waste categories and works the General App Feedback queue.

## Shell

- Persistent **240 px left navigation rail**, header **CleanOps Admin**.
- Nav links: Overview (`/admin/overview`) · Applications (`/admin/applications`, with a pending-count badge) · Companies (`/admin/companies`) · Waste Categories (`/admin/categories`) · Feedback Tickets (`/admin/tickets`). At the bottom: Admin Profile (`/admin/profile`) and Log Out.
- Top-right: admin chip (avatar initials, full name, `PLATFORM_ADMIN`).
- Every frame is named with its exact route, e.g. `30 · /admin/applications · PENDING`.

## Design tokens (shared by all screens)

| Token | Value |
|---|---|
| Navy (sidebar, headings) | `#0B1F3B` |
| Orange (CTAs / accent) | `#F58220` |
| Canvas background | `#FAF8F5` |
| Card / border | `#FFFFFF` / `#E3E7EE` |
| Error / success | `#E5484D` / `#2E9B3E` |
| Amber (warning) | `#FFF4E0` / `#F5A623` |
| Font | Plus Jakarta Sans |
| Frame size | 1440 × 900 |
| Navigation rail | 240 wide |

Status, ticket and account badges are the same shared component used on the mobile screens and look the same here.

---

## Screen 29 — `/admin/login` and `/admin/overview`

**Admin Login** (`POST /api/v1/auth/login`)
- Centered card: Email, Password (show/hide), **Sign in**.
- **403 `RBAC_ACCESS_DENIED`** banner when a mobile role (`CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER`) tries to sign in to the Admin Web Console: "This console is for Platform Admins only… Please use the CleanOps mobile app instead."
- **401** "Invalid credentials" banner; field validation ("Email is required", "Password is required"); **Signing in…** state with the button disabled.

**Platform Overview** (`GET /api/v1/admin/stats/platform`)
- 4 KPI cards: **Pending Applications**, **Active Companies**, **Total System Reports**, **Open GENERAL_APP_FEEDBACK Tickets**.
- Two quick-action tables: **Latest Pending Applications** (with *Review* actions) and **Newest General Feedback Tickets**, each with a *View all* link.
- Loading: skeleton cards and table rows. Empty: zero KPIs and "No pending applications" / "No open feedback tickets".

Frames: `/admin/login` Default · 403 RBAC_ACCESS_DENIED (mobile role) · 401 Invalid credentials · Validation (required fields) · Signing in… · `/admin/overview` Platform Overview · Loading (skeleton) · Empty.

## Screen 30 — `/admin/applications`

Backend: `AdminApplicationController` (`/api/v1/admin/applications`).

- Filter tabs: **PENDING · APPROVED · REJECTED · WITHDRAWN · All** (each with a count) and a search input (applicant or company).
- Table: applicant (avatar, full name, email), company and region, capacity (Ops managers · Team members), submitted date, status badge, **Review →**.
- **Application Detail drawer** (slide-over) shows the exact `ApplicationView` fields: applicant `fullName` / email, `companyName`, `regionName`, `headquartersAddress`, `registrationNo`, `description`, `contactEmail`, `contactPhone`, `maxOpsManagers`, `maxTeamMembers`, `status`, `submittedAt`, `reviewedAt`, `rejectionReason` (shown in a red block when REJECTED). Footer actions **Reject** and **Approve** appear only for PENDING.
- **Approve confirmation modal** (`POST …/approve`): explains the company is provisioned with `active = TRUE`, starts in Setup Mode with 0 teams, a unique `inviteCode` is generated, and the applicant becomes the ACTIVE Company Manager. Success toast shows `CompanyView.inviteCode`.
- **Reject modal** (`POST …/reject`): `rejectionReason` textarea is mandatory; a blank reason shows the inline red error "Rejection reason is required".
- `409 STATE_CONFLICT` is returned by the server when the application is no longer PENDING.
- Empty: "No applications found". Loading: skeleton rows.

Frames: PENDING · APPROVED · REJECTED · WITHDRAWN · All + search · Empty (no search match) · Loading (skeleton) · Detail drawer — PENDING · Detail drawer — REJECTED · Approve modal (POST /approve) · Approved — success toast with inviteCode · Reject modal (reason required) · Reject modal (reason entered) · Rejected — success toast.

## Screen 31 — `/admin/companies` and `/admin/categories`

**Registered Companies** (`GET /api/v1/admin/companies`)
- Columns: company name, region name, **inviteCode** (with copy icon), Ops Managers `occupied / max`, Team Members `occupied / max` (progress bars), **Active Teams** count, status.
- **Setup Mode** pill appears next to the count when a company has 0 active teams. Active/inactive status is a badge.
- Footer note: occupied = ACTIVE + PENDING_APPROVAL staff.
- Empty: "No companies yet". Loading: skeleton.

**Waste Categories** (`GET /categories`, `POST /api/v1/admin/categories`, `PATCH /api/v1/admin/categories/{id}`)
- Table of the 5 canonical YOLOv8 classes: **Plastic, Paper/Cardboard, Glass, Metal, Organic/Trash**, with description, active badge and **Edit**.
- **New Category** button and a warning callout: renaming or deactivating a category changes the live YOLOv8 AI class mapping used for new reports.
- **Create / Edit Category modal**: Name (required, ≤ 100 characters, with counter), Description (optional), Active toggle. Create with a blank name shows "Name is required (max 100 characters)". Turning Active off in Edit shows an amber warning that deactivating removes the category from the YOLOv8 mapping for new reports while existing reports keep their category.
- Saved toast: "Category updated".

Frames: `/admin/companies` Registered Companies · Loading (skeleton) · Empty · `/admin/categories` Waste Categories (5 YOLOv8 classes) · Loading (skeleton) · Create Category modal · Create Category — name required · Edit Category modal (PATCH) · Edit Category — deactivate warning · Category saved — toast.

## Screen 32 — `/admin/tickets` and `/admin/profile`

**Platform General App Feedback queue** (`GET /tickets`, scoped to `GENERAL_APP_FEEDBACK` where `reportId == null`)
- Filter tabs: **OPEN · IN_REVIEW · RESOLVED · CLOSED** (with counts).
- Split view: ticket list (subject, snippet, creator, relative time, status badge) and detail panel (subject, description, **Submitted by** with role badge, timeline: created, reviewed by, resolved at, resolution note).
- Actions: **OPEN → Claim Ticket** (`/claim` → `IN_REVIEW`). **IN_REVIEW → Resolve Ticket** opens a modal with a **required** `resolutionNote` ("Resolution note is required" when blank) (`/resolve`).
- RESOLVED shows a read-only footer "Resolved — waiting for the creator to confirm or reject the resolution". CLOSED shows "Confirmed by the creator. This ticket is closed."
- There is **no** `REPORT_ISSUE` handling and **no Escalate** action on this screen.
- Empty: "No OPEN tickets" with "Select a ticket" in the detail panel. Loading: skeleton.

**Admin Profile** (`/admin/profile`)
- Read-only identity card: avatar, name, `PLATFORM_ADMIN` and ACTIVE badges, account info (email, auth provider, role, account status).
- Edit card: **Full name** and **Phone** are editable (`PATCH /users/me`), email is read-only. **Save Changes** is disabled until edited.
- **Log Out** button. No Delete Account (Platform Admin accounts cannot be deleted from the console).
- States: Default (Save disabled) · Edited (Save enabled) · Validation error (phone, max 30 characters) · Saving…

Frames: `/admin/tickets` OPEN (Claim Ticket) · IN_REVIEW (Resolve Ticket) · RESOLVED (read-only) · CLOSED (read-only) · Empty (no OPEN tickets) · Loading (skeleton) · Resolve modal (note required) · Resolve modal (note entered) · After Claim → IN_REVIEW (toast) · After Resolve → RESOLVED (toast) · `/admin/profile` Default (Save disabled) · Edited (Save enabled) · Validation error (phone) · Saving…

---

## Notes for implementation

- Badge values come straight from the enums in the OpenAPI contract; labels are shown as the enum value.
- Error banners use the API error code as the title (`RBAC_ACCESS_DENIED`, `STATE_CONFLICT`) with the server message as the body.
- `RBAC_ACCESS_DENIED` is the code defined for this task; it does not appear in the repository yet. `AdminApplicationController` currently rejects non-admins with `403 FORBIDDEN`.
- Endpoints listed in the OpenAPI contract but not yet implemented in the backend on `main`: `GET /admin/companies`, `POST /admin/categories`, `PATCH /admin/categories/{id}`, `POST /tickets/{id}/claim`, `POST /tickets/{id}/resolve`, `GET /admin/stats/platform`. These screens follow the contract.
- `GET /categories` returns only ACTIVE categories, so the category manager needs an admin listing that includes inactive ones to show the Active toggle for every row.
- The repository already has `frontend/admin_web/`; this spec lives in `frontend/web/` as requested by the task.
- Clicking through the prototype follows the flow starts named "Admin …" on the page.
- Sample names, emails, companies and invite codes in the design are placeholder data.
