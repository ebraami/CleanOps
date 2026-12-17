# Company Manager — Mobile UI Spec (Screens 16–20)

Figma: https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=427-2
Page: **Company Manager Flow (Screens 16–20)** in the *Graduation Project* file.

Role: `COMPANY_MANAGER` (ACTIVE). Mobile only. The Company Manager owns one company: profile and capacity, staff approvals, Team/Area setup, read-only report oversight and escalated tickets.

## Shell

- Bottom navigation (5 tabs): Dashboard · Company · Staff · Teams · Tickets. Reports are opened from the Dashboard (Company Reports card and Reports by Area rows).
- Top bar: company title, plus a personal-profile icon that opens `/company/account` (Screen 20).
- Every frame is named with its exact route, e.g. `16 · /company/dashboard · Active (activeTeams > 0)`.

## Design tokens (shared by all screens)

| Token | Value |
|---|---|
| Navy (text, headings) | `#0B1F3B` |
| Orange (primary / accent) | `#F58220` |
| Screen background | `#FAF8F5` |
| Card / border | `#FFFFFF` / `#E3E7EE` |
| Secondary text | `#4B5563` |
| Error / success | `#E5484D` / `#2E9B3E` |
| Font | Plus Jakarta Sans |
| Screen width / side padding | 390 / 24 |
| Primary button | 342×58, radius 29 (white fill, 2px orange stroke) |
| Secondary button | 342×54 |
| Modal buttons | 278×50 |
| Input | 342×54, radius 18 |

Status/severity/priority/ticket/account badges are one shared component and look the same on every screen.

---

## Screen 16 — `/company/dashboard` and `/company/profile`

**Dashboard**
- Header: company name.
- **Setup Mode** (`activeTeams == 0`): "Setup Required" banner explaining the company needs a 1:1 Team and Area with an ACTIVE Operations Manager and at least one ACTIVE cleaner. Button **Go to Teams →**. KPIs show zeros and "No reports yet".
- **Active** (`activeTeams > 0`): company KPIs — Resolution Rate, Open Backlog, Active Teams (x / y), Escalated Tickets.
- **Staff capacity** card: Operations Managers `active + pending / max` and Cleaners (Team Members) `active + pending / max`, each with an "N active · N pending" line.
- **Company Reports** summary (total · resolved) and **Reports by Area** rows (area, totals, resolution %, open count). Tapping opens Screen 19.
- Loading state: skeleton.

**Company Profile & Invite Code** (`/company/profile`)
- Invite code card with **Copy Code** and **Regenerate**.
- Regenerate opens a confirm modal: the current code stops working immediately.
- Profile card: name, status, region, contact email/phone, max Ops Managers / max Team Members, occupied counts (active + pending).
- Button **Edit Profile & Capacity**.

**Edit Company Profile & Capacity** (form)
- Fields: Company name, Region name, Contact email, Contact phone (optional), Headquarters address (optional), Registration no. (optional), Description (optional), Max Operations Managers (min 1), Max Team Members (min 1), Company status.
- **409 `CAPACITY_EXCEEDED`**: lowering a maximum below the currently ACTIVE + PENDING_APPROVAL count shows an error banner and highlights the field with the occupied count.

Frames: Setup Mode · Active · Loading · Edit Company Profile & Capacity · Edit 409 CAPACITY_EXCEEDED · Regenerate Invite Code modal · Company Profile & Invite Code.

## Screen 17 — `/company/staff`

- Segmented tabs: **Pending Approval (n)** · Operations Managers · Team Members · Rejected.
- Staff card: avatar initials, full name, email, phone, role badge, account-status badge, team (or "No team assigned"), applied/approved/rejected date.
- Pending cards have **Review & Decide**, which opens the decision sheet:
  - `TEAM_MEMBER`: **Assign to Team** dropdown is required (list from `GET /teams`, each option shows `members / max`). Buttons **Approve & Assign** and **Reject**.
  - `OPERATIONS_MANAGER`: approved directly into the company pool; buttons **Approve** and **Reject**.
- **Reject** opens a confirm modal ("Reject staff application?"). It cannot be undone from the app.
- Statuses shown: PENDING_APPROVAL, ACTIVE, SUSPENDED, REJECTED.
- Empty: "No pending applications". Loading: skeleton.

Frames: Pending Approval · Operations Managers · Team Members · Rejected · Empty · Loading · Decision sheet (TEAM_MEMBER) · Decision sheet (Assign-to-Team dropdown) · Decision sheet (OPERATIONS_MANAGER) · Reject modal.

## Screen 18 — `/company/teams-areas`

Rule shown in the header: **1 Team = 1 Service Area**.

- **Team card**: name, status (INACTIVE (Setup) / ACTIVE), Ops Manager, cleaners `n / max`, and the **paired Area** block (name, zone code, GPS center, radius, description).
- Actions: **Edit Team**, **Edit Area**, **Activate**. A team with no Area shows "No Area paired yet" and a **Define Area** button.
- **Create Team** form: Team name, Operations Manager (ACTIVE only; the dropdown lists only managers without a team), Max members (optional, min 1). New teams start INACTIVE.
  - If no manager is free, the dropdown shows "No free Operations Manager" with a **Go to Staff →** link.
- **Define Area / Edit Area (PATCH)**: Area name, Zone code (optional), GPS center (draggable pin, Lat/Lng), Coverage radius (km), Description (optional).
- **Edit Team (PATCH)**: name, Operations Manager, max members; changes apply immediately.
- **Activate** → **409 `STATE_CONFLICT`** banner when the team lacks a paired Area, an ACTIVE Operations Manager, or at least one active cleaner.
- Empty: "No teams yet". Loading: skeleton.

Frames: List — Setup (INACTIVE teams) · List — ACTIVE teams · Empty · Loading · Create Team · Define Area · Edit Area · Activate → 409 STATE_CONFLICT · Edit Team · Create Team — OM dropdown (none free).

## Screen 19 — Reports (read-only) and Escalated Tickets

**`/company/reports`**: list of all company reports (reached from the Dashboard). Each card shows area/zone, time, status badge, category, severity and priority badges, and a **Cleanup proof** strip (BEFORE / AFTER thumbnails with a proof badge, or "NO PROOF YET"). Loading: skeleton.

**`/company/reports/:id`**: read-only detail — BEFORE/AFTER photos, status, area, address, reported date, description, AI assessment (category, severity score + level, priority), cleanup proof (status, completion notes, reviewed date). Footer note: Company Managers cannot edit reports.

**`/company/tickets`**: tickets of type `REPORT_ISSUE` with status `ESCALATED` (escalated by Operations Managers). Card: type pill, status badge, subject, description, linked report (thumbnail, address, report status), "Escalated … ago", **Resolve Ticket**.
- Resolve opens a modal with a **required** `resolutionNote` and the helper "The citizen will see this note on the resolved ticket."
- Validation: empty note shows "Resolution note is required".
- Empty: "No escalated tickets".

Frames: Company Reports · Escalated Tickets · Resolve Ticket modal · Resolve Ticket — resolutionNote required · Escalated — Empty · Reports Loading · Report Detail (read-only).

## Screen 20 — `/company/account` (personal profile)

Reached from the top-bar icon. Same layout as the shared profile screen: avatar and name, role and account-status badges, editable full name and phone (`PATCH /users/me`), read-only account info (email, role, company, account status), **Save Changes** (disabled until edited), **Log Out**. No Delete Account.

States: Default (Save disabled) · Edited (Save enabled) · Validation error (phone) · Saving…

---

## Notes for implementation

- All badge values come straight from the enums in the OpenAPI contract; labels are shown as the enum value.
- Error banners use the API error code as the title (`CAPACITY_EXCEEDED`, `STATE_CONFLICT`) with the server message as the body.
- Clicking through the prototype follows the flow starts named "Company …" on the page.
- Sample names, addresses and photos in the design are placeholder data; the report photos are AI-generated stand-ins.
