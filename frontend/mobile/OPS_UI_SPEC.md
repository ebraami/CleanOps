# Operations Manager — Mobile UI Spec (Screens 21–24)

Figma: https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=443-2
Page: **Operations Manager Flow (Screens 21–24)** in the *Graduation Project* file.

Role: `OPERATIONS_MANAGER` (ACTIVE). Mobile only. The Operations Manager leads one Team paired with one Area. They triage the area's reports, dispatch them to the team, review cleanup proofs, and handle `REPORT_ISSUE` tickets from citizens in the area.

## Shell

- Bottom navigation (4 tabs): Dashboard (`/ops/dashboard`) · Assignments (`/ops/assignments`) · Team (`/ops/team`) · Profile (`/ops/profile`).
- Every frame is named with its exact route and state, e.g. `22 · /ops/assignments · Proof Review — PENDING_REVIEW`.
- Design tokens and the shared badge component are the same as the other manager flows: navy `#0B1F3B`, orange `#F58220`, Plus Jakarta Sans, 390 wide, 24 px side padding, primary button 342×58, modal buttons 278×50.

---

## Screen 21 — `/ops/dashboard` — Area reports and dispatch

**Dashboard**
- Header with the area name and zone code, plus a team line ("Nasr City — Team A · 2 active cleaners").
- KPI cards: **Open Area Backlog**, **PENDING_AI Queue**, **REOPENED Alerts**, **Pending Proof Reviews**.
- "AREA REPORTS" list with filter chips: All, ANALYZED, PENDING_AI, REOPENED, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, RESOLVED, CANCELLED. Selecting a chip filters the list.
- Report card: before photo, address, status badge, category (or "Pending AI"), severity as `LEVEL · score` (for example "MEDIUM · 5.6"), priority badge, reported time.
- Empty state per filter. Loading: skeleton.

**Report Detail** (by status)
| Status | Actions |
|---|---|
| ANALYZED | **Dispatch** |
| PENDING_AI | Notice "AI analysis unavailable — category, severity & priority are null", then **Retry AI Analysis** (shows "Retrying…") and **Dispatch to Team** |
| REOPENED | **Dispatch** |
| ASSIGNED / later | read-only |

Detail shows the BEFORE photo, address and map, AI assessment (category, severity score and level, priority) and timeline.

**Dispatch to Team** (`POST /assignments`)
- Bottom sheet: the report, the manager's own paired Team (ACTIVE, paired area, active cleaners) with the note "Only your own paired Team can receive this dispatch", optional **Instructions** for the crew, and **Confirm Dispatch** / **Cancel**.
- **409 `STATE_CONFLICT`** banner: "This report already has an active assignment."

Frames: Dashboard — All · Filter PENDING_AI · Filter REOPENED · Empty (Filter CANCELLED) · Loading · Report Detail — ANALYZED · PENDING_AI (Retry + Dispatch) · PENDING_AI (Retrying…) · REOPENED · ASSIGNED (read-only) · Dispatch sheet · Dispatch 409.

## Screen 22 — `/ops/assignments` — Queue and proof review

**Assignments queue**
- Filter chips: All, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, COMPLETED, CANCELLED.
- Assignment card: thumbnail, address, assignment status badge, crew/team, instructions snippet, assigned time.
- Empty and Loading states.

**Assignment Detail**
- Detail shows the team, the Ops Manager, assigned / started times and the instructions.
- ASSIGNED and IN_PROGRESS: **Cancel & Re-route** (`POST /assignments/{id}/cancel`) opens a confirm modal. Helper text: re-routes the report to the 2nd optimal active Team & Area.
- **409 `STATE_CONFLICT`** when no second active Team covers the report location: "No second active Team covers this location, so the report cannot be re-routed. Keep the assignment or ask your Company Manager to add coverage."

**Proof Review** (`PENDING_REVIEW`, `POST /proofs/{id}/review`)
- Side-by-side BEFORE and AFTER photos, crew completion notes, submitted time.
- **Approve** (shows "Approving…") sets the proof APPROVED.
- **Reject & Rework** opens a sheet with a required **reason** (`reviewNotes`). Empty reason shows a validation error. Rejecting keeps both the Assignment and the Report IN_PROGRESS so the crew can resubmit.
- Tapping the AFTER photo opens a **fullscreen preview**.

Frames: Assignments — All · Filter PENDING_REVIEW · Empty · Loading · Detail ASSIGNED · Detail IN_PROGRESS · Cancel & Re-route modal · 409 STATE_CONFLICT · Proof Review · Approving… · Photo Preview · Reject — reason required · Reject — reason entered.

## Screen 23 — `/ops/team` — My Team & Area and Area Tickets

Two segments: **My Team & Area** and **Area Tickets**.

**My Team & Area** (`GET /companies/me/staff`, `GET /areas`)
- Paired Area card: name, zone code, coverage radius, GPS center, area status, mini map.
- Cleaners list: avatar, name, phone, account status, with `n / max` in the header.
- Loading: skeleton.

**Area Tickets** (type `REPORT_ISSUE` from citizens in the area)
- Ticket card: type pill, status badge, subject, description, linked report card (thumbnail, address, report status), created time.
- Actions by status:
  - OPEN → **Claim Ticket** (becomes IN_REVIEW)
  - IN_REVIEW → **Resolve Ticket** (`POST /tickets/{id}/resolve`, required `resolutionNote`) or **Escalate to Company Manager** (`POST /tickets/{id}/escalate`, confirm modal)
  - ESCALATED → read-only pill "Escalated to Company Manager"
  - RESOLVED → shows the resolution note
- Empty and Loading states.

Frames: My Team & Area · Loading · Area Tickets (OPEN / IN_REVIEW / ESCALATED / RESOLVED) · After Claim · Empty · Loading · Resolve Ticket · Resolve — note required · Escalate confirm · After Escalate.

## Screen 24 — `/ops/profile`

Shared profile layout: avatar and name, role and account-status badges, editable full name and phone (`PATCH /users/me`), read-only email, role, company, account status and team, **Save Changes**, **Log Out**. No Delete Account.

States: Default (Save disabled) · Edited (Save enabled) · Validation error (phone) · Saving…

---

## Open points for the backend

- The "Pending Proof Reviews" KPI has no field in the operational KPI payload (`/stats/operations`). Either the app counts assignments in `PENDING_REVIEW`, or the backend adds `pendingProofReviewsCount`.
- Assignment and Proof response shapes are not implemented yet. The UI uses these fields: Assignment (`report`, `team`, `operationsManager`, `status`, `instructions`, `assignedAt`, `startedAt`, `completedAt`) and Proof (`photoUrl`, `completionNotes`, `reviewStatus`, `reviewNotes`, `submittedAt`, `reviewedAt`).
- Sample names, addresses and photos in the design are placeholder data; the report photos are AI-generated stand-ins.
