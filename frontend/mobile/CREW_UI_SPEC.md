# Field Crew — Mobile UI Spec (Screens 25–28)

Figma: https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=458-2
Page: **Field Crew Flow (Screens 25–28)** in the *Graduation Project* file.

Role: `TEAM_MEMBER` (ACTIVE). Mobile only. Crew members see only their own team's cleanup assignments and can only file `GENERAL_APP_FEEDBACK` tickets.

## Shell

- Bottom navigation (3 tabs): **My Tasks** (`/crew/tasks`) · **Tickets** (`/crew/tickets`) · **Profile** (`/crew/profile`).
- Every frame is named with its exact route and state, e.g. `26 · /crew/tasks/:id · State C — Rework required`.
- Tokens: navy `#0B1F3B`, orange `#F58220`, error `#E5484D`, amber callouts `#FFF4E0`, Plus Jakarta Sans, 390 wide, 24 px side padding, primary button 342×58.

---

## Screen 25 — `/crew/tasks` — Task queue

- Header: **"Hello, `<firstName>`"** and the active team pill (`team.name`).
- Three counters: **Assigned**, **In Progress**, **Pending Review**.
- Filter chips (`GET /assignments`): All, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, COMPLETED, CANCELLED.
- Task card:
  - left thumbnail (`report.beforePhotoUrl`)
  - address (`addressText`)
  - assignment status pill
  - category (or "Pending AI"), severity and priority badges
  - Operations Manager instructions (one-line snippet)
  - assigned / submitted / completed time
- Tapping a card opens Screen 26.
- Loading: skeleton cards. Empty: **"No cleanup assignments in your queue right now."**

Frames: All · Filter IN_PROGRESS · Filter PENDING_REVIEW · Filter CANCELLED · Empty · Loading.

## Screen 26 — `/crew/tasks/:id` — Task detail and cleanup proof

Common top section (all states): incident photo (`beforePhotoUrl`) with status badge, location card (`areaName`, `addressText`, lat/lng, mini map, **Open in Maps**), AI summary (category, severity, priority), "Instructions from Operations" callout, and a timeline (`assignedAt`, `startedAt`, `completedAt`).

| State | Assignment status | What the crew sees |
|---|---|---|
| A | ASSIGNED | Orange **Start Cleanup** button (`POST /assignments/{id}/start` → IN_PROGRESS, sets `startedAt`). "Starting…" while the call runs. |
| B | IN_PROGRESS (no proof yet) | AFTER photo uploader (**required**), optional completion notes, **Submit Cleanup Proof**. |
| C | IN_PROGRESS (latest proof REJECTED) | Red/amber **Rework required** banner with the Ops Manager's exact `reviewNotes`, then a fresh uploader and notes form. |
| D | PENDING_REVIEW | Submitted AFTER proof card with notes, amber card "Awaiting Operations Manager review". Upload controls are locked. |
| E | COMPLETED | Read-only APPROVED proof with `reviewedAt` and `reviewNotes`. |
| E | CANCELLED | "Cancelled by Operations" notice. |

**State B details**
- Uploader card: **Camera** and **Gallery** buttons open a source picker sheet.
- Upload goes directly to Firebase Storage with a grant from `POST /storage/upload-grant` (ADR-004). A linear progress bar with percentage shows while uploading.
- After upload: preview, file name and size, "Uploaded" tag, and **Retake**.
- Upload failure: error text and **Retry upload**.
- `completionNotes` is a multiline, optional field ("Add cleanup notes or observations (optional)").
- **Submit Cleanup Proof** (`POST /assignments/{id}/proofs` → PENDING_REVIEW) stays disabled until the AFTER upload has completed. While submitting, the button shows "Submitting…" and the form is locked.

Frames: A — ASSIGNED · A — Starting… · B — empty uploader · B — Uploading · B — Upload failed · B — Photo ready · B — Submitting · Photo source picker · C — Rework required · D — PENDING_REVIEW · E — COMPLETED · E — CANCELLED.

## Screen 27 — `/crew/tickets` — Tickets

- Ticket list (`GET /tickets`). Card: type pill (`GENERAL_APP_FEEDBACK`), status badge (OPEN, IN_REVIEW, RESOLVED, CLOSED, CANCELLED), subject, description, `resolutionNote` when present, and created / resolved time.
- **+** button in the top bar opens the **New Ticket** sheet (`POST /tickets`).
  - Ticket type is locked to `GENERAL_APP_FEEDBACK`; `reportId` is null. The sheet states "App Feedback / Field Issue → Platform Admin". There is no report dropdown and no `REPORT_ISSUE` option.
  - **Subject**: required, 3–200 characters, live counter `n/200`.
  - **Description**: required, minimum 5 characters.
  - Inline validation errors under each field; **Submit Ticket** is disabled until the form is valid.
- Actions by status:
  - OPEN → **Edit** (same sheet, pre-filled, `PATCH /tickets/{id}`) and **Delete** (confirm modal, `DELETE /tickets/{id}`). Only OPEN tickets can be edited or deleted.
  - IN_REVIEW → read-only.
  - RESOLVED → **Confirm Resolution** (→ CLOSED) and **Reject Resolution** (→ back to IN_REVIEW), both `POST /tickets/{id}/confirm`.
  - CLOSED and CANCELLED → read-only.
- After Confirm / Reject a short confirmation toast appears.
- Empty: "No tickets yet". Loading: skeleton.

Frames: Ticket list · Empty · Loading · New Ticket (empty) · New Ticket (validation errors) · New Ticket (filled, counter) · Edit Ticket (pre-filled) · Delete confirm · After Confirm Resolution · After Reject Resolution.

## Screen 28 — `/crew/profile`

Same layout as the shared profile screen. Avatar and name; role badge `TEAM_MEMBER` and account-status badge; editable full name and phone (`PATCH /users/me`); read-only account info: email, auth provider, role, company, account status, team. **Save Changes** (disabled until edited) and **Log Out**. No Delete Account.

States: Default (Save disabled) · Edited (Save enabled) · Validation error (phone) · Saving…

---

## Notes for implementation

- Crew members never see tasks of other teams; the list is scoped by the server.
- The proof flow follows the contract: rejecting a proof keeps the assignment IN_PROGRESS, so state C reuses state B's uploader.
- Sample names, addresses, times and photos in the design are placeholder data; the report photos are AI-generated stand-ins.
