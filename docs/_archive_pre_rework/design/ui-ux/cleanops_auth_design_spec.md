# CleanOps — Authentication & 3-Role Onboarding: UI/UX Design Spec

Sprint 1 · Source of truth for field keys: `docs/diagrams/FIELD_CONTRACT.md` (Sections 1A, 1B, 1C, 2) and `schema_v1.sql`.
Flow checked against: `docs/diagrams/onboarding-and-approval-flow.png`.
Figma file (inspect link): [Graduation Project — page `CleanOps Screens`](https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=0-1)
Direct URL: https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=0-1
Frames are numbered left to right in the order below.
Layer naming convention: every input layer is named `Input/<apiJsonKey>` (for example `Input/companyName`), so Figma Inspect shows the exact API key. Placeholder text layers are named `Placeholder (<apiJsonKey>)`.

---

## 0. Frame index (exact Figma frame names)

| # | Frame name | Purpose |
|---|---|---|
| 01 | `01 - Splash Screen (logo)` | Splash (plays an intro animation, then goes to Onboarding) |
| 02 | `02 - Onboarding 01` | Onboarding |
| 03 | `03 - Onboarding 02` | Onboarding |
| 04 | `04 - Onboarding 03` | Onboarding |
| 05 | `05 - Auth: Landing` | Landing / Welcome (**Log In** and **Create Account**) |
| 06 | `06 - Login (Remember Me)` | Shared Login, default state |
| 07 | `07 - Login (Account Pending Approval)` | Shared Login, `403 PENDING_APPROVAL` banner |
| 08 | `08 - Login (Application Rejected)` | Shared Login, `403 REJECTED` banner with `rejectionReason` |
| 09 | `09 - Auth: Role Selection` | Role Selection (three cards, not a dropdown) |
| 10 | `10 - Sign Up (roles)` | Citizen Signup |
| 11 | `11 - Operator Profile (Company)` | Operator / Company Signup |
| 12 | `12 - Team Profile (Field Team Member)` | Team Member Signup |
| 13 | `13 - Auth: Pending Approval` | Pending Approval |
| 14 | `14 - Resident Home` | Citizen Home (destination after Citizen signup or login) |

Helper frames for prototype animations (`… — intro (start)`) sit in a separate row below the main row. They are not screens.

---

## 1. Design tokens

### Colors
| Token | Hex | Usage |
|---|---|---|
| Executive Navy | `#0B1F3B` | Headings, body text, icons, card borders |
| Action Orange | `#F58220` | Primary accent, button border + glow, links, badges |
| Sunlit Ceramic | `#FAF8F5` | Screen background |
| Surface | `#FFFFFF` | Fields, cards, buttons |
| Field border | `#E3E7EE` | Input borders |
| Text secondary | `#4B5563` | Subtitles, placeholders |
| Text hint | `#6B7280` | Helper text |
| Disabled card | `#D9DADE` | Unselected role card on signup pages |
| Success green | `#2E9B3E` | Completed step dots |
| Pending banner | fill `#FFF4E0`, stroke `#F5A623`, title `#7A4A00` | Account Pending Approval / approval notices |
| Rejected banner | fill `#FDECEC`, stroke `#E5484D`, title `#8A1F17` | Application Rejected |
| Info notice | fill `#EAF2FB`, stroke `#9DB8D8` | Informational notices |

> Note: the task brief lists Action Orange as `#EA580C`. The app uses the lighter `#F58220` (approved by the designer). Swap one token if the team standard is `#EA580C`.

### Typography — Plus Jakarta Sans
| Style | Size / Weight |
|---|---|
| Screen title | 21–26 / Bold–ExtraBold |
| Hero title (Pending Approval) | 25 / ExtraBold |
| Section / card title | 12–17 / Bold–ExtraBold |
| Body / subtitle | 13.5–14.5 / Regular |
| Field text | 14.5 / Regular |
| Button label | 18 / SemiBold |
| Helper / notice | 12.5 / Regular |
| Badge | 11.5 / SemiBold |

### Spacing & shape
- Canvas 390 × 844. Horizontal padding **24**.
- Input on Login and Citizen Signup: 342 × **54**, radius **16**, border 1, vertical pitch **64**.
- Input on Operator and Team signup: 342 × **48**, radius **16**, vertical pitch **56**.
- Primary button: 342 × **58**, radius **29** (pill), fill `#FFFFFF`, border **2.5 Action Orange**, glow `0 0 18 spread 2 rgba(245,130,32,.8)` + `0 6 16 rgba(245,130,32,.35)`.
- Role card on signup pages: 106 × 94, radius **20**, gap **12**, three in a row (x = 24, 142, 260). Selected: white fill, orange 2 px border, orange check badge. Unselected: gray fill, no border, gray radio.
- Role card on Role Selection: 342 × 128, radius **20**, border 1.8 Navy, icon circle 64.
- Banner / notice: radius 14–16, border 1.2–1.5.
- Icons: Lucide-style, stroke 1.8, size 20–32.

---

## 2. Screens, fields and API keys

### 2.1 Landing / Welcome — `05 - Auth: Landing`
Logo, tagline "Smart Cities, Cleaner Tomorrow", primary buttons **Log In** → Login and **Create Account** → Role Selection.

### 2.2 Shared Login — `POST /api/v1/auth/login` (Contract 2)
| UI label | Layer / JSON key | Rules |
|---|---|---|
| Email | `Input/email` → `email` | Non-blank, trimmed + lowercased |
| Password | `Input/password` → `password` | `401` on mismatch |

Three frames:
1. `06 - Login (Remember Me)` — default.
2. `07 - Login (Account Pending Approval)` — amber banner "Account Pending Approval" for `403` + `PENDING_APPROVAL`.
3. `08 - Login (Application Rejected)` — red banner "Application Rejected" for `403` + `REJECTED`, shows the admin's `rejectionReason` (Term 2 admin decision field).

UI extras that are **not** part of the API contract: Remember Me, Forgot Password, Continue with Google, Continue with Microsoft. They are visual only and are not sent to `/auth/login`.

### 2.3 Role Selection — `09 - Auth: Role Selection`
Three interactive cards (not a dropdown):
| Card | Description | Badge | Next |
|---|---|---|---|
| Citizen | Report street waste immediately | — | Citizen Signup (10) |
| Operator / Cleaning Company | Manage dispatch & teams | **Requires Approval** | Operator Signup (11) |
| Field Team Member | Join an approved company | **Requires Approval** | Team Member Signup (12) |

On the three signup pages the same three cards appear in compact form as a role switcher: Citizen, Operator / Cleaning Team, Field Team Member.

### 2.4 Citizen Signup — `10 - Sign Up (roles)` — `POST /api/v1/auth/signup` (Contract 1A)
| UI label | Layer / JSON key | Validation |
|---|---|---|
| Full Name | `Input/name` → `name` | Required, non-blank, max 255 (`users.name` is NOT NULL) |
| Email Address | `Input/email` → `email` | Valid email, trimmed + lowercased, unique (`409`) |
| Password | `Input/password` → `password` | Min 8 chars |
| Confirm Password | `Input/confirmPassword (client-side only)` | Must equal `password`. **Not sent to the API** |

Server forces `role=CITIZEN` and `account_status=ACTIVE`, returns a JWT. Success → Citizen Home (`14 - Resident Home`).

### 2.5 Operator / Company Signup — `11 - Operator Profile (Company)` — `POST /api/v1/auth/signup/operator` (Contract 1B)
| UI label | Layer / JSON key | Validation |
|---|---|---|
| Company Name | `Input/companyName` → `companyName` | Non-blank, max **180** |
| Service Area | `Input/serviceArea` → `serviceArea` | Non-blank, max **150** |
| Contact Phone Number | `Input/phone` → `phone` | Valid phone string |
| Manager Name | `Input/name` → `name` | Non-blank, max 255 |
| Work Email | `Input/email` → `email` | Valid, unique |
| Password | `Input/password` → `password` | Min 8 |
| Confirm Password | `Input/confirmPassword (client-side only)` | Client-side only |

Creates the company as pending and the user as `PENDING_APPROVAL` (`202 Accepted`) → **Pending Approval** (13).

### 2.6 Team Member Signup — `12 - Team Profile (Field Team Member)` — `POST /api/v1/auth/signup/team-member` (Contract 1C)
| UI label | Layer / JSON key | Validation |
|---|---|---|
| Full Name | `Input/name` → `name` | Non-blank, max 255 |
| Email Address | `Input/email` → `email` | Valid, unique |
| Contact Phone Number | `Input/phone` → `phone` | Valid phone string |
| Company Code (invite code) | `Input/companyCode` → `companyCode` | Must match an approved `companies.invite_code` |
| Password | `Input/password` → `password` | Min 8 |
| Confirm Password | `Input/confirmPassword (client-side only)` | Client-side only |

Links the user to the company and saves `PENDING_APPROVAL` (`202 Accepted`) → **Pending Approval** (13).
Fields that do not exist in the contract or database (Team/Crew Name, Worker ID, Supervisor Name) were removed.

### 2.7 Pending Approval — `13 - Auth: Pending Approval`
Status icon (hourglass), title "Application Pending Approval", explanation, "What happens next" (3 steps), **Back to Login** button → Login (06).

---

## 3. Flow
Prototype starts at `01 - Splash Screen` → Onboarding 02–04 (Skip jumps to Landing) → Landing.
```
Landing (05) ─ Log In ───────────▶ Login (06) ─ success ─▶ Home (14)
             └ Create Account ▶ Role Selection (09)
                                   ├ Citizen ──▶ Citizen Signup (10) ──▶ Home (14)       [ACTIVE, JWT]
                                   ├ Operator ─▶ Operator Signup (11) ─▶ Pending Approval (13) ─▶ Login (06)
                                   └ Team ─────▶ Team Signup (12) ─────▶ Pending Approval (13) ─▶ Login (06)
Login 403 PENDING_APPROVAL ▶ screen 07   ·   Login 403 REJECTED ▶ screen 08 (+ rejectionReason)
```
Screens 07 and 08 are API result states of Login, not separate navigation targets. In the prototype they have their own starting points.
Term 2 (not designed here): ADMIN approves or rejects companies (sets `companies.status`, generates `invite_code`, stores the rejection reason); an approved OPERATOR approves crew members.
Demo Operator and Team accounts are pre-activated (`ACTIVE`) for Term 1 gate testing.

## 4. Verification checklist
- [x] Every input layer is named `Input/<jsonKey>` and matches `FIELD_CONTRACT.md` 1A / 1B / 1C / 2.
- [x] Only `confirmPassword` has no API key (client-side check).
- [x] Citizen Signup includes `name`.
- [x] Team Signup contains exactly `name`, `email`, `phone`, `companyCode`, `password` (+ client-side confirm).
- [x] Operator Signup contains exactly `companyName`, `serviceArea`, `phone`, `name`, `email`, `password` (+ client-side confirm).
- [x] Login uses `email` and `password` only; states for 403 PENDING_APPROVAL and 403 REJECTED exist.
- [x] Role selection uses three cards, not a dropdown.
- [x] Frame numbers in this spec match the Figma frames (01–14).

## 5. Open items for the team
1. Confirm Action Orange token (`#F58220` used vs `#EA580C` in the brief).
2. Remember Me, Google and Microsoft on Login are visual only (not in the API contract). Keep or remove?
