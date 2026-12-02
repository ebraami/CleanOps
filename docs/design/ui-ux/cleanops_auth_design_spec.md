# CleanOps — Authentication & 3-Role Onboarding: UI/UX Design Spec

Sprint 1 · Source of truth for field keys: `docs/diagrams/FIELD_CONTRACT.md` (Sections 1A, 1B, 1C, 2)
Figma file: **Graduation Project** (page `CleanOps Screens`), frames numbered `05`–`13` (`NN - Auth: …`). Screen order in the file: 01 Splash, 02–04 Onboarding, 05–13 Auth, 14 Resident Home.
Layer naming convention: every input layer is named `Input/<apiJsonKey>` (e.g. `Input/companyName`), so Inspect shows the exact API key.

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
| Success green | `#2E9B3E` | Completed step dots |
| Pending banner | fill `#FFF4E0`, stroke `#F5A623`, title `#7A4A00` | Account Pending Approval / approval notices |
| Rejected banner | fill `#FDECEC`, stroke `#E5484D`, title `#8A1F17` | Application Rejected |
| Info notice | fill `#EAF2FB`, stroke `#9DB8D8` | Citizen "straight to home" notice |

> Note: the task brief lists Action Orange as `#EA580C`. The app uses the lighter `#F58220` (approved by the designer). Swap one token if the team standard is `#EA580C`.

### Typography — Plus Jakarta Sans
| Style | Size / Weight |
|---|---|
| Screen title | 21–26 / Bold–ExtraBold |
| Hero title (Pending) | 25 / ExtraBold |
| Section / card title | 17 / ExtraBold |
| Body / subtitle | 14–14.5 / Regular |
| Field text | 14.5 / Regular |
| Button label | 18 / SemiBold |
| Helper / notice | 12.5 / Regular |
| Badge | 11.5 / SemiBold |

### Spacing & shape
- Canvas 390 × 844. Horizontal padding **24**.
- Input: 342 × 52 (login 54), radius **16**, border 1, shadow `0 4 12 rgba(26,38,77,.10)`, gap **10** between fields.
- Primary button: 342 × **58**, radius **29** (pill), fill `#FFFFFF`, border **2.5 Action Orange**, glow `0 0 18 spread 2 rgba(245,130,32,.8)` + `0 6 16 rgba(245,130,32,.35)`.
- Role card: 342 × 128, radius **20**, border 1.8 Navy, icon circle 64.
- Banner / notice: radius 14–16, border 1.2–1.5.
- Icons: Lucide-style, stroke 1.8, size 20–32.

---

## 2. Screens, fields, API keys

### 2.1 Landing / Welcome — `05 - Auth: Landing`
Logo, tagline "Smart Cities, Cleaner Tomorrow", primary CTAs **Log In** → Login, **Create Account** → Role Selection.

### 2.2 Role Selection — `06 - Auth: Role Selection`
Three interactive cards (not a dropdown):
| Card | Description | Badge | Next |
|---|---|---|---|
| Citizen | Report street waste immediately | — | Citizen Signup |
| Operator / Cleaning Company | Manage dispatch & teams | **Requires Approval** | Operator Signup |
| Field Team Member | Join an approved company | **Requires Approval** | Team Member Signup |

### 2.3 Citizen Signup (`07 - Auth: Citizen Signup`) — `POST /api/v1/auth/signup` (Contract 1A)
| UI label | Layer / JSON key | Validation |
|---|---|---|
| Full Name | `Input/name` → `name` | Non-blank, max 255 |
| Email | `Input/email` → `email` | Valid email, trimmed + lowercased, unique (`409`) |
| Password | `Input/password` → `password` | Min 8 chars |
| Confirm Password | `Input/confirmPassword (client-side only)` | Must equal `password`. **Not sent to the API** (not in the contract) |

Server forces `role=CITIZEN`, `accountStatus=ACTIVE`. Success → Citizen Home (`14 - Resident Home`).

### 2.4 Operator Signup (`08 - Auth: Operator Signup`) — `POST /api/v1/auth/signup/operator` (Contract 1B)
| UI label | JSON key | Validation |
|---|---|---|
| Manager Name | `name` | Non-blank, max 255 |
| Work Email | `email` | Valid, unique |
| Password | `password` | Min 8 |
| Contact Phone | `phone` | Valid phone string |
| Company Name | `companyName` | Non-blank, max **180** |
| Service Area | `serviceArea` | Non-blank, max **150** |

Saved as `PENDING_APPROVAL` (`202 Accepted`) → **Pending Approval** screen. Notice shown: "Requires admin approval…".

### 2.5 Team Member Signup (`09 - Auth: Team Member Signup`) — `POST /api/v1/auth/signup/team-member` (Contract 1C)
| UI label | JSON key | Validation |
|---|---|---|
| Full Name | `name` | Non-blank, max 255 |
| Email | `email` | Valid, unique |
| Password | `password` | Min 8 |
| Phone | `phone` | Valid phone string |
| Company Code (invite code) | `companyCode` | Must match an approved `companies.invite_code` |

Saved as `PENDING_APPROVAL` → **Pending Approval** screen.

### 2.6 Shared Login — `POST /api/v1/auth/login` (Contract 2)
| UI label | JSON key | Rules |
|---|---|---|
| Email | `email` | Non-blank, trimmed + lowercased |
| Password | `password` | `401` on mismatch |

Frames (3 states):
1. `10 - Auth: Login` — default.
2. `11 - Auth: Login (Account Pending Approval)` — banner for `403` + `PENDING_APPROVAL`.
3. `12 - Auth: Login (Application Rejected)` — banner for `403` + `REJECTED`, shows `rejectionReason` (Term 2 admin decision field).

### 2.7 Pending Approval — `13 - Auth: Pending Approval`
Status icon (hourglass), title "Application Pending Approval", explanation, "What happens next" (3 steps), **Back to Login** button.

---

## 3. Flow
Prototype starts at `01 - Splash Screen` (auto-advances after 2.5 s) → Onboarding 02–04 (Skip jumps to Landing) → Landing.
```
Landing ─ Log In ───────────────▶ Login ─ success ─▶ Home
        └ Create Account ▶ Role Selection
                              ├ Citizen ──▶ Citizen Signup ──▶ Citizen Home (ACTIVE)
                              ├ Operator ─▶ Operator Signup ─▶ Pending Approval ─▶ Login
                              └ Team ─────▶ Team Member Signup ▶ Pending Approval ─▶ Login
Login 403 PENDING_APPROVAL ▶ banner   ·   Login 403 REJECTED ▶ banner (+ rejectionReason)
```
Demo Operator & Team accounts are pre-activated (`ACTIVE`) for Term 1 gate testing.

## 4. Verification checklist
- [x] Every input layer is named `Input/<jsonKey>` and matches `FIELD_CONTRACT.md` 1A / 1B / 1C / 2.
- [x] Only `confirmPassword` has no API key (client-side check).
- [x] Role selection uses three cards, not a dropdown.
- [x] Light version of every screen, ordered 05–13.

## 5. Open items for the team
1. Confirm Action Orange token (`#F58220` used vs `#EA580C` in the brief).
2. `docs/diagrams/onboarding-and-approval-flow.png` was not available when this spec was drafted; verify the flow against it.
3. Confirm whether Citizen signup should include a "Confirm Password" field (kept in UI, not sent to API).
