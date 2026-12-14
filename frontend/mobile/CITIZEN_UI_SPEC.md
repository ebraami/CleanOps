# CleanOps Mobile — Citizen UI Spec (Screens 10–15)

**Scope:** Citizen mobile flow after login — Home, New Report, My Reports, Report Detail, Tickets, Profile — plus the persistent 4-tab Citizen Bottom Navigation Bar. Admin Web and Push Notifications are out of scope (Term 2).
**Figma:** Graduation Project → page **Citizen Flow (Screens 10–15)** — https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=306-2 (Light, English)
**Continues:** `frontend/mobile/AUTH_UI_SPEC.md` (screens 01–09). Base tokens are unchanged: Navy `#0B1F3B`, Action Orange `#F58220`, Ceramic `#FAF8F5`, Plus Jakarta Sans.
**Contract:** `docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml`, `docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/`.
Legacy keys `name`, `companyCode`, `serviceArea` and the role `OPERATOR` are not used anywhere.

> **Verification note.** Every key and enum below was checked against the copy of `cleanops-api-openapi.yaml` available when this spec was written. Items the Team Leader confirmed are on `main` but that were not in that copy are marked ⚠ in section 7; please re-check them against the latest `main` before merge.

---

## 0. Page layout & prototype

| Section | Frames (Light) |
|---|---|
| 10 · `/citizen/home` | Default · Loading (skeleton) · Empty |
| 11 · `/citizen/report/new` | Empty (photo required) · Uploading photo · Ready to submit · Submitting · **422 AREA_NOT_SERVED modal** · Result A **ANALYZED** · Result B **PENDING_AI** · Edit Report (pre-filled, PATCH) |
| 12 · `/citizen/reports` | Default (All) · Filter RESOLVED · Empty filter · Loading (skeleton) · Pull-to-refresh |
| 13 · `/citizen/reports/:id` | PENDING_AI (awaiting AI) · ANALYZED (edit enabled) · IN_PROGRESS (locked) · RESOLVED + cleanup proof · REOPENED · Delete confirmation modal · Reopen confirmation modal |
| 14 · `/citizen/tickets` | List · Empty · Create sheet — REPORT_ISSUE · Create sheet — GENERAL_APP_FEEDBACK · Edit sheet (PATCH, pre-filled) · Delete ticket modal |
| 15 · `/citizen/profile` | **Reuses Screen 09** (approved). Copies of 09 Default + Delete modal with the Bottom Nav, so the Profile tab works inside this page |
| 16 · Auth entry bridge | Copies of `02 · /login · Default` and `04 · /register/citizen · Filled` wired to Home |
| 17 · Design Tokens | Card "Citizen Design Tokens — Light" (status, severity, priority, ticket, review, nav, hero CTA) |

**Prototype flow starts:** `Citizen Flow — from Login (Light)`, `Citizen Flow — from Sign-up (Light)`, `Citizen Home — Light`.

**Why section 16 exists.** Figma prototype links cannot point to a frame on another page. Login and Citizen Sign-up live on the Auth page, Home lives on this page, so the two entry screens are copied here and their *Log In*, *Create Account* and *Continue / Sign up with Google* buttons go to `/citizen/home`. The originals on the Auth page keep their stand-in link to the Profile screen. The same reasoning applies to section 15: the Profile tab links to the copies there, and the originals in section 09 also got the Bottom Nav.

Bottom Nav wiring (every screen that has it): Home → 10 Default · Reports → 12 Default · Tickets → 14 List · Profile → 15 Default.

---

## 1. Shared components

### Citizen Bottom Navigation Bar (`Citizen Bottom Nav`)
- Visible on the 4 main tabs: Home `/citizen/home`, Reports `/citizen/reports`, Tickets `/citizen/tickets`, Profile `/citizen/profile`. Hidden on pushed screens (New Report, Report Detail) and behind sheets/modals' scrim.
- Size 390×80, fill `#FFFFFF`, 1 px top border `#E3E7EE`. Each tab 97.5×80: icon 24 + label 11.
- Active tab: icon and label `#F58220`, label Bold 11, 3 px orange indicator (26 wide) on the top edge. Inactive: `#8A93A6`, label SemiBold 11.

### Buttons (same standardized controls as the Auth spec)
| Control | Spec |
|---|---|
| Primary | 342×58, r29, border 2 px `#F58220`, white fill, label SemiBold 18 navy, orange glow. Disabled: border 45 % opacity, grey label, no glow |
| **Hero CTA (Home only)** | 342×58, r29, **fill `#F58220`**, white label SemiBold 18 + plus icon, orange glow — as requested for "+ Report Street Waste". Used on one screen only |
| Secondary | 342×54, r27, border 1.5 px `#E3E7EE`, label SemiBold 16 |
| Warning (Reopen) | Secondary shape with coral border `#F0705A`, label `#A63A27` |
| Modal buttons | 278×50, r25, label SemiBold 16 (confirm = orange, destructive = `#E5484D`, cancel = outlined) |
| Small pills | 34–36 high, label SemiBold 12–13 (photo picker, Retake/Remove) |

### Badge anatomy
Auto-layout pill, radius 12, 1 px border, padding 10/5 (sm: 10/3), label **Bold 11**, label text = the raw enum value. Severity badges have a 6 px dot before the label. Priority badges are outline-only (white fill, coloured border/label). All colours in section 5.

### Cards
White, r18, 1 px `#ECEFF5`, soft shadow (blur 12, y 4, `#1A264D` 10 %). Screen title Bold 26, app-bar title Bold 19, section labels SemiBold 11.5 orange letter-spacing 0.6, helper Medium 12 — identical to the Auth spec.

---

## 2. Screens

### 10 · Citizen Home — `/citizen/home`
- **Header:** `Hello, <firstName>` (first word of `fullName`), served-area pill (`location.areaName`, or "Area Overview"), static notification bell with unread dot — **no notifications screen** (Push is Term 2).
- **Hero CTA:** "+ Report Street Waste" → `/citizen/report/new`.
- **Area Impact KPI cards** — `GET /stats/area` (anonymized, no PII): *Total Reports in Area*, *Resolved Cleanups* (`RESOLVED` count), *Active / In-Progress Cleanups*.
- **Recent Reports:** latest 3 of the user's reports — thumbnail (`beforePhotoUrl`), `location.addressText`, status badge, `createdAt` — and "View All →" → `/citizen/reports`. Row tap → `/citizen/reports/:id`.
- **States:** Loading shimmer skeleton · Empty ("No waste reports in your area yet" / "Tap + Report Street Waste to start"; KPI cards show 0).

### 11 · New Waste Report — `/citizen/report/new` (`POST /reports`, `CreateReportRequest`)
| UI | JSON key | Rule |
|---|---|---|
| Waste Photo card (Take Photo / From Gallery → preview, Retake, Remove, linear progress) | `photoUrl` | **Required**, URI. Flow: `POST /storage/upload-grant` → direct PUT → URL. No category selector — the AI classifies |
| Map pin + "Use Current GPS" + coordinate chip | `latitude`, `longitude` | **Required** (−90…90 / −180…180) |
| Input "Street / Landmark Address (Optional)" | `addressText` | optional, max 255 |
| Textarea "e.g., Overflowing bin near school gate" under *Additional Notes (Optional)* | `description` | optional, max 2000 |

- **Submit Report** is disabled until the photo upload succeeded **and** coordinates are valid; Submitting state shows a spinner.
- **422 AREA_NOT_SERVED** → modal "Area Not Served Yet — CleanOps does not operate in this area/region yet. Try adjusting the pin or check back soon." Actions: **Adjust Location** (back to the form) · Go Back.
- **Result A — ANALYZED** (`201`): success check, AI result card with `categoryName`, `severityLevel` badge, `priority` badge, status badge; CTA **View Report** → detail.
- **Result B — PENDING_AI** (`201`): amber info card "Report Submitted — AI Analysis Pending", severity/priority shown as *Pending*; CTA **View My Reports**.
- **Edit Report** (`PATCH /reports/{reportId}`): the same form, pre-filled, title "Edit Report", button *Save Changes*; reachable from Report Detail only while the report is not assigned (409 once ASSIGNED).

### 12 · My Reports — `/citizen/reports` (`GET /reports`)
- Top bar "My Reports" + orange **+** quick-report button.
- Horizontal status chips: `All, PENDING_AI, ANALYZED, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, RESOLVED, REOPENED, CANCELLED` (active chip = orange fill). `SUBMITTED` exists in the enum and has a badge colour, but is not in the requested chip list.
- **Report card (`ReportResponse`):** square thumbnail (`beforePhotoUrl`) · title `location.addressText` · relative `createdAt` · status badge · if analysed: `categoryName` chip + `severityLevel` badge + `priority` badge; if `PENDING_AI`: grey pill "Pending AI Analysis".
- **States:** Default · Filter RESOLVED · Empty filter ("No CANCELLED reports" + *Clear filter*) · Loading skeleton · Pull-to-refresh indicator.

### 13 · Report Detail — `/citizen/reports/:id` (`GET /reports/{reportId}`)
- **App bar:** back · "Report Details" · Edit (`PATCH`, pencil) · Delete (`DELETE`, trash). Both are dimmed with the note "Editing and deleting close once a crew is assigned." from `ASSIGNED` onward.
- **Original submission card:** photo area — for `RESOLVED` reports **two photos side by side** (`beforePhotoUrl` | `proofs[].photoUrl`, each 155×188, `BEFORE` / `AFTER` tags, green check chip on the AFTER photo; RTL order mirrored: BEFORE on the right); for all other statuses a single before hero (318×188). Then status badge, `createdAt`, `location.addressText` + `location.areaName`, `description`, 5-step timeline (Submitted → Analyzed → Assigned → In progress → Resolved).
- **AI Assessment card:** `categoryName`, `severityScore` (0–10 scale, e.g. 6.40) + `severityLevel`, `priority` — or the amber banner **"Awaiting AI Assessment"** while `PENDING_AI`.
- **Cleanup Proof card** (`CitizenSafeProofView`, shown when `proofs` exist / `RESOLVED`): no photo (the AFTER photo is shown in the pair above), `completionNotes`, `reviewStatus` badge (`PENDING | APPROVED | REJECTED`), `reviewedAt`.
  - **PII rule:** crew attribution is always the fixed label **"Verified Field Crew"**. Never the cleaner's name, phone, or any identifier (the API already strips `submittedBy` for citizens).
- **Reopen Report** (warning button, `POST /reports/{reportId}/reopen`, only on `RESOLVED`) → confirmation modal "Waste still present?" / "Reopen for re-dispatch…" → status becomes `REOPENED` and a "Reopen requested" banner is shown.
- **Delete** (`DELETE /reports/{reportId}` → `CANCELLED`, 409 if already assigned) → confirmation modal.

### 14 · Tickets & Support — `/citizen/tickets`
- Top: "Support & Tickets", **+ New Ticket**.
- **Ticket card:** `subject`, `ticketType` pill, status badge, linked-report snippet (when `reportId != null`), created time. `OPEN` tickets show **Edit** (`PATCH /tickets/{ticketId}`) and **Delete** (`DELETE /tickets/{ticketId}`). `RESOLVED` tickets show **Confirm Resolution** (`POST /tickets/{ticketId}/confirm`).
- **Create sheet** (`CreateTicketRequest`):
  | UI | Key | Rule |
  |---|---|---|
  | Type cards: "Issue with a Waste Report" (→ Company/Ops), "App Issue / General Feedback" (→ Platform Admin) | `ticketType` | required: `REPORT_ISSUE` \| `GENERAL_APP_FEEDBACK` |
  | Linked report dropdown (own reports) | `reportId` | **required and shown only for `REPORT_ISSUE`**; hidden/`null` for `GENERAL_APP_FEEDBACK` |
  | Subject + counter `0/200` | `subject` | required, 3–200 |
  | Description | `description` | required (min 5) |
- **Edit sheet:** same sheet pre-populated, title "Edit Ticket", button *Save Changes*. Type and linked report are shown read-only; only `subject` and `description` are editable.
- **Delete** → confirmation modal (ticket becomes `CANCELLED`; only while `OPEN`).

### 15 · Citizen Profile — `/citizen/profile`
Reuses **Screen 09** exactly (avatar initials, `fullName`, role + status badges, editable `fullName` / `phone` via `PATCH /users/me`, read-only email / role / account status / `authProvider`, Save Changes, Log Out, Delete My Account modal → `DELETE /users/me` → `/login`). Only change: the Citizen Bottom Nav was added (Profile tab active). Staff profile is unchanged (no nav, no Delete).

---

## 3. Report status — `ReportResponse.status`
| Enum | Meaning | Colour family | bg | border | text |
|---|---|---|---|---|---|
| `SUBMITTED` | received | Amber | `#FFF4E0` | `#F5A623` | `#7A4A00` |
| `PENDING_AI` | waiting for YOLOv8 | Amber | `#FFF4E0` | `#F5A623` | `#7A4A00` |
| `ANALYZED` | classified | Blue | `#E8F1FD` | `#3B82F6` | `#1D4E9E` |
| `ASSIGNED` | crew assigned | Blue | `#E8F1FD` | `#3B82F6` | `#1D4E9E` |
| `IN_PROGRESS` | cleanup running | Orange | `#FFF4E8` | `#F58220` | `#B85A0C` |
| `PENDING_REVIEW` | proof awaiting review | Indigo | `#EEEDFD` | `#6366F1` | `#3C3FA8` |
| `RESOLVED` | cleaned | Green | `#E8F5EA` | `#2E9B3E` | `#1E6B2B` |
| `REOPENED` | citizen reopened | Coral | `#FDEEEA` | `#F0705A` | `#A63A27` |
| `CANCELLED` | cancelled by citizen | Neutral grey | `#F0F2F5` | `#A0A7B4` | `#4B5563` |

## 4. Severity, priority, proof review, tickets
| Group | Value | bg | border | text |
|---|---|---|---|---|
| `severityLevel` (dot badge) | `LOW` | `#E8F5EA` | `#2E9B3E` | `#1E6B2B` |
| | `MEDIUM` | `#FFF8DB` | `#E0B400` | `#6B5500` |
| | `HIGH` | `#FFF4E8` | `#F58220` | `#B85A0C` |
| | `CRITICAL` | `#FDECEC` | `#E5484D` | `#8A1F17` |
| `priority` (outline badge, white fill) | `LOW` | — | `#A0A7B4` | `#4B5563` |
| | `NORMAL` | — | `#3B82F6` | `#1D4E9E` |
| | `HIGH` | — | `#F58220` | `#B85A0C` |
| | `URGENT` | — | `#E5484D` | `#8A1F17` |
| `reviewStatus` | `PENDING` | `#FFF4E0` | `#F5A623` | `#7A4A00` |
| | `APPROVED` | `#E8F5EA` | `#2E9B3E` | `#1E6B2B` |
| | `REJECTED` | `#FDECEC` | `#E5484D` | `#8A1F17` |
| ticket `status` | `OPEN` | `#E8F1FD` | `#3B82F6` | `#1D4E9E` |
| | `IN_REVIEW` | `#FFF4E8` | `#F58220` | `#B85A0C` |
| | `ESCALATED` | `#FDEEEA` | `#F0705A` | `#A63A27` |
| | `RESOLVED` | `#E8F5EA` | `#2E9B3E` | `#1E6B2B` |
| | `CLOSED` / `CANCELLED` | `#F0F2F5` | `#A0A7B4` | `#4B5563` |
| `ticketType` | `REPORT_ISSUE` | `#EEEDFD` | `#6366F1` | `#3C3FA8` |
| | `GENERAL_APP_FEEDBACK` | `#F1EEFB` | `#8B5CF6` | `#4B2FA8` |

(The same values are shown visually in the Figma card "Citizen Design Tokens — Light".)

## 5. Endpoint ↔ screen map
| Screen | Calls |
|---|---|
| 10 Home | `GET /stats/area`, `GET /reports` (latest 3) |
| 11 New / Edit report | `POST /storage/upload-grant`, direct PUT, `POST /reports` (201 / **422**), `PATCH /reports/{reportId}` (409 if assigned) |
| 12 My Reports | `GET /reports` (status filter) |
| 13 Detail | `GET /reports/{reportId}`, `DELETE /reports/{reportId}`, `POST /reports/{reportId}/reopen` |
| 14 Tickets | `GET /tickets`, `POST /tickets`, `PATCH /tickets/{ticketId}`, `DELETE /tickets/{ticketId}`, `POST /tickets/{ticketId}/confirm` |
| 15 Profile | `PATCH /users/me`, `DELETE /users/me` |

## 6. PII masking
- Citizen never sees the cleaner's name, phone or identity — only the label **Verified Field Crew**.
- Area stats on Home are aggregated counts only.
- Delete Account anonymizes the user's personal info (see Screen 09).

## 7. Open points (for the Team Leader review)
1. ⚠ **Not in the yaml copy used for this spec** (Team Leader says they are on `main`): response shape of `GET /stats/area` (KPI field names are not named in the frames), `TicketResponse` and the ticket `status` enum, request bodies of `PATCH /reports/{reportId}` and `PATCH /tickets/{ticketId}`. Frame layer names use the UI labels for these until the DTOs are confirmed.
2. **Ticket status naming.** The request lists `IN_PROGRESS` for tickets; the contract text uses **`IN_REVIEW`** (`/claim` moves `OPEN → IN_REVIEW`, and a rejected resolution returns to `IN_REVIEW`). The design uses `IN_REVIEW`. Please confirm.
3. **Confirm vs. reject resolution.** `POST /tickets/{ticketId}/confirm` lets the creator confirm (`CLOSED`) **or reject** (`IN_REVIEW`). Only *Confirm Resolution* was requested and designed; a "Not resolved" action can be added if wanted.
4. **Hero CTA** is a filled orange button (as requested) while every other primary button is the white/orange-border standard. Kept as a single-screen exception.
5. **Edit Report** screen was not described in the request; it reuses the New Report form pre-filled.
6. **Bell icon** on Home is static (no screen) per the Team Leader decision.
7. `SUBMITTED` has a badge colour but no filter chip (not in the requested chip list).
8. Figma cannot link across pages — see the section 15 / 16 note in section 0.

## 8. Variants on the Figma page (added Dec 2026)

Every section 10–16 on the page "Citizen Flow (Screens 10–15)" exists in four variants, side by side in one row (same y):

| Column | Variant | Section fill | Frame suffix |
|---|---|---|---|
| 1 | English Light (the handoff version) | `#DDE3EC` | `· Light` |
| 2 | English Dark | `#2B3445` | `· Dark` |
| 3 | Arabic RTL Light | `#DDE3EC` | `· AR Light` |
| 4 | Arabic RTL Dark | `#2B3445` | `· AR Dark` |

- Section 17 (Design Tokens) exists in English Light and Dark only. Token values are technical references and are not translated.
- Arabic uses Cairo (same weights as Plus Jakarta Sans), letter-spacing 0. Layout is mirrored; back arrows and chevrons point the other way; status bar, logos and spinners are not mirrored. Enum values (`ANALYZED`, `HIGH`, `REPORT_ISSUE`, …) stay in English because they are API values.
- The prototype is wired separately inside each variant (no link crosses from one variant to another). Each variant has its own flow starting points (from Login, from Sign-up, Citizen Home).
- The Citizen Bottom Nav was also added to the citizen profile frames of section 09 (English and Arabic) on the Auth pages.
- Screen 11 has an extra frame "Edit Report · Pre-filled (PATCH)" (reuse of the Create screen).
- **Real photos are shown (Team Leader decision, UIX-2 change request).** The citizen sees the uploaded waste photo (`beforePhotoUrl`) and the crew's AFTER cleanup photo (`proofs[].photoUrl`) so they can verify the cleanup and decide whether to Reopen. Sample photos are used in the mockups (AI-generated stand-ins: one BEFORE/AFTER pair per location, i.e. the AFTER photo shows the same place and camera angle as its BEFORE photo, cleaned). Where: Screen 11 photo preview (Uploading / Ready / Edit, 126 px), Screen 12 and Home card thumbnails (80 / 52 px, square, centre-crop), Screen 13 *Original submission* hero (318×188) and *Cleanup Proof* AFTER photo (318×170, `AFTER` tag top-left).
- **Status chip on the photo + before/after (Team Leader follow-up).** Photos stay the primary content; the report status is shown as a clear chip *on* the photo, never as an icon-only replacement.
  - Report card (Screen 12): non-resolved cards show the before photo (80×80) with a status chip at its bottom corner (icon + short label: Submitted/Pending/Analyzed/Assigned/In Progress/In Review/Reopened/Cancelled, same palette as the status badges; bottom-left in LTR, bottom-right in RTL). `RESOLVED` cards show **two** photos side by side (each 48×80): `BEFORE` tag (navy) on `beforePhotoUrl` and `AFTER` tag (green) + green check chip on `proofs[].photoUrl`. RTL order: BEFORE on the right, AFTER on the left. This needs `proofs[].photoUrl` in the `GET /reports` list response (to be confirmed with backend; otherwise show the before photo + Resolved chip only).
  - Home recent rows: 52×52 thumbnail with an icon-only circle chip (18 px) for non-resolved rows; `RESOLVED` rows show BEFORE + AFTER thumbnails (44×52 each).
  - Detail (Screen 13): status badge on the before photo plus a `BEFORE` tag (bottom corner); for `RESOLVED` the AFTER photo sits next to it with an `AFTER` tag and a check chip (Team Leader: the details screen shows both photos).
  - Chip/tag node names: `Chip/photo status/<STATUS>`, `Tag/BEFORE`, `Tag/AFTER`; after-thumbnail node: `Photo/photoUrl (after thumbnail)`.
- Photo node names for the Flutter/design hand-off: `Photo/beforePhotoUrl`, `Photo/beforePhotoUrl (thumbnail)`, `Photo/photoUrl (after)`, `Photo preview/photoUrl`. Images are loaded from the URL returned by the API with `BoxFit.cover`; show a neutral skeleton while loading and the existing grey image icon only as the error/empty fallback.
- **Categories** use the 5 canonical CleanOps categories only (`cleanops_data.yaml` / `02_seed.sql`): `Plastic`, `Paper/Cardboard`, `Glass`, `Metal`, `Organic/Trash`. Mockup mapping: Al-Nasr Rd → Organic/Trash, Makram Ebeid → Paper/Cardboard, El-Tahrir → Plastic, Abbas El-Akkad → Glass (PENDING_AI, no chip yet), Mostafa El-Nahas → Metal.
- **`severityScore` is on a 0–10 scale** (`severity_calculator.py`): `HIGH` is 5.0–7.49 out of 10.0, shown as e.g. `HIGH  6.40` (Screen 13 AI Assessment). Never show 0–1 values.
- **Typography** is summarised on the *Citizen Design Tokens* card (Light and Dark): Plus Jakarta Sans — H1 Bold 26, app-bar title Bold 19, body Regular 14, helper Medium 12, section label SemiBold 11.5 (letter-spacing 0.6, uppercase), badge Bold 11, button label SemiBold 16 (primary 18).
- Only the English Light variant is delivered to the team file; Dark and Arabic stay in the working file unless the team asks.

## 9. Figma file layout (team file "Graduation Project")

Figma link (page "Citizen Flow (Screens 10–15)"): https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=306-2

Page **"Citizen Flow (Screens 10–15)"** — English Light only. Sections are stacked top to bottom at x = 0 with a 200 px gap, in this order:

| # | Section | Frames |
|---|---|---|
| 10 | `/citizen/home` | 3 (Default, Loading, Empty) |
| 11 | `/citizen/report/new` | 8 (Empty, Uploading, Ready, Submitting, 422 modal, Result A, Result B, Edit Report) |
| 12 | `/citizen/reports` | 5 (Default, Filter, Empty filter, Loading, Pull-to-refresh) |
| 13 | `/citizen/reports/:id` | 7 (5 statuses + Delete modal + Reopen modal) |
| 14 | `/citizen/tickets` | 6 (List, Empty, Create ×2, Edit, Delete modal) |
| 15 | `/citizen/profile` (reuses 09) | 3 (reference note + Default + Delete modal) |
| 16 | Auth entry bridge | 2 (copies of 02 Login and 04 Citizen Sign-up) |
| 17 | Design Tokens card | 1 |

- All section backgrounds are `#DDE3EC` so white screens and the white bottom nav stay visible.
- Prototype: 132 links, none broken. Start points: **Citizen Flow — from Login (Light)**, **from Sign-up (Light)**, **Citizen Home — Light**. Figma cannot link across pages, which is why section 15 and 16 hold copies of the profile / login / sign-up frames.
- The Citizen Bottom Nav was also added to the six citizen profile frames of section 09 on page "CleanOps Screens" (not linked, because that is another page). The staff profile has no nav.
- Profile "Validation error" frame: the three bottom buttons were tightened by 6–20 px so the nav does not cover "Delete My Account".
