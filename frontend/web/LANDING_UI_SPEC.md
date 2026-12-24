# CleanOps Public Product Landing Website — UI Specification

Design-only specification for the public landing website. It documents the Figma pages **CleanOps Landing Website (Desktop + Mobile)** and **Components (Landing Web)**.

- Figma pages (Graduation Project file):
  - CleanOps Landing Website (Desktop + Mobile): https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=667-2
  - Components (Landing Web): https://www.figma.com/design/atuicd34UfzTsjNoH8DxFT/Graduation-Project?node-id=667-3
- Scope: UI design only. No HTML, Flutter or backend code is part of this deliverable.
- Priority: low. Nothing here blocks the mobile app or the Admin Web Console.
- Viewports: Desktop **1440** wide, Mobile **390** wide.
- Not touched: `frontend/mobile`, `frontend/admin_web`.
- Source of truth for facts: repository code and docs (OpenAPI, ADRs, `ai/inference`, Flutter app, `pubspec.yaml`, `build.gradle.kts`). Where the task text and the LLD differ, the task text wins.

---

## 1. Design tokens

| Token | Value | Use |
|---|---|---|
| Navy | `#0B1F3B` | Headings, footer, navy bands, secondary button outline |
| Orange | `#F58220` | Primary CTA fill, active indicators, accents |
| Orange (text) | `#B85A0C` | Orange text and links on light backgrounds (AA contrast) |
| Canvas | `#FAF8F5` | Page background |
| Card | `#FFFFFF` | Cards, alternate section bands |
| Border | `#E3E7EE` | Card and divider strokes |
| Text secondary | `#4B5563` | Body copy |
| Placeholder | `#6B7280` | Input placeholders |
| Success | `#2E9B3E` | Success banner, check icons |
| Error | `#E5484D` (helper text `#B42318`) | Validation |
| Amber | `#F5A623` stroke on `#FFF4E0` | Warnings, placeholders |

- Font: **Plus Jakarta Sans** only. H1 48 (mobile 32–34), H2 32–36 (mobile 28), body 16 (mobile 15–16).
- Primary CTA is an orange fill with a **navy label** (contrast 6.2:1). White text on this orange is 2.59:1 and is not used.
- Layout: desktop side padding 120 (content width 1200); mobile side padding 24 (content width 342).
- Section bands alternate Canvas and White. The footer is navy.
- Shape: rounded cards, inputs with 12 px radius, fully rounded (pill) buttons.

## 2. Page and frame inventory

Frame naming: `Page / State · route · viewport`. All frames are 1440 or 390 wide. State frames are cropped to the viewport (modals) or to the relevant section (form states).

| # | Page | Route | Frames (desktop / mobile) |
|---|---|---|---|
| 1 | Home | `/` | `Home / Default · / · 1440` (3707) and `· 390` (5670); `Home / Mobile Drawer · / · 390` (844); `Home / Role Switcher - Company Manager`, `- Operations Manager`, `- Field Crew`, `- Platform Admin` at 1440 and 390 |
| 2 | Download | `/download` | `Download / Default` (1882 / 2474); `Download / QR Code Modal` (900 / 844); `Download / Unavailable Build` (1978 / 2620) |
| 3 | Roles | `/roles` | `Roles / Default` (5208 / 7754) |
| 4 | Partners | `/partners` | `Partners / Default` (2476 / 3768) |
| 5 | Support | `/support` | `Support / Default` (2271 / 2702); `Support / Form - Focused`, `- Validation Error`, `- Submitting`, `- Sent Confirmation` |
| 6 | Privacy Policy | `/privacy` | `Privacy Policy / Default` (2512 / 3168) |
| 7 | Terms of Service | `/terms` | `Terms of Service / Default` (2416 / 3097) |
| 8 | 404 | `/404` | `404 / Not Found` (1012 / 1140) |

Prototype flow starts: **Landing — Desktop** (Home 1440) and **Landing — Mobile** (Home 390).

## 3. Shared elements

### 3.1 Navbar (desktop 1440 × 72)
- Left: CleanOps logo (links to `/`).
- Links: How It Works, Roles, Download APK, For Companies, Support. The active page link is orange with a 2 px underline.
- A subtle secondary link with a lock icon: **Admin Console**. It points to the separate Admin Web Console app and is not part of this site.
- Right: primary button **Download App** (to `/download`).
- Sticky on scroll with a bottom border.

### 3.2 Navbar (mobile 390 × 64) and drawer
- Logo left, hamburger right.
- Drawer (390 × 844): close icon, six rows (Home, How It Works, Roles, Download APK, For Companies, Support) each with a chevron, Admin Console, and a full-width **Download App** button.

### 3.3 Footer (navy)
- Brand block: logo, "Smart Cities, Cleaner Tomorrow", one-line product description.
- Columns: **Product** (Home `/`, Roles `/roles`, Download `/download`), **Ecosystem** (Partners `/partners`, Admin Web Console), **Legal** (Privacy Policy `/privacy`, Terms of Service `/terms`), **Support** (Support & FAQ `/support`).
- Bottom line: copyright. On mobile the columns become a 2 × 2 grid.

### 3.4 Buttons
Height 48–56, pill shape, 16 px SemiBold label. Variants: Primary (default, hover, disabled), Secondary (navy outline; default, hover), On navy (white outline), Orange outline. Hover darkens the orange to a deeper tone; disabled uses a pale blue-grey fill with grey label.

## 4. Page specifications

### 4.1 Home `/`
1. **Hero**: eyebrow pill, H1 "From a photo to a cleaned street.", subtitle, two CTAs — **Download Android APK** (orange) and **Partner Your Company** (navy outline) — and a note "Android app · Citizens sign in with Google". Right side (desktop) or below (mobile): device showcase with two real Citizen screens and an **AI Waste Analysis** card.
2. **AI card**: status pill ANALYZED, the 5 classes (Plastic, Paper/Cardboard, Glass, Metal, Organic/Trash), severity score (example 7.8 / 10, CRITICAL) and priority (URGENT). Labelled "Sample result for illustration".
3. **Metrics strip**: 5 waste categories · 1 Team : 1 Area · Before / After · 5 roles.
4. **How It Works** (4 steps): Citizen reports → AI scores severity → Operations dispatches → Proof and review. The AI step mentions the `PENDING_AI` fallback.
5. **Role switcher**: five tabs — Citizen, Company Manager, Operations Manager, Field Crew, Platform Admin. Each tab shows a title, a short description, four capability bullets and a real screen preview (phone for mobile roles, browser for the Platform Admin). Default tab is Citizen. Each tab state is a separate frame wired with prototype links.
6. **Partnership banner** (navy card) with **Partner Your Company** and **See how onboarding works**, next to a quick **Get the CleanOps app** card (about 70 MB · Android 7.0 or newer · Install guide link).
7. **Footer**.

### 4.2 Download `/download`
- Release card: version `v1.0.0 (build 1)`, APK size about 70 MB, requires Android 7.0 (API 24) or newer, install type Direct APK download, SHA-256 checksum badge (placeholder), buttons **Download APK** (primary) and **Show QR Code** (secondary).
- QR panel: "Scan to download on your phone" with a placeholder QR and a "Placeholder QR · replaced at release" pill.
- Install guide: three step cards (Download the .apk, Allow the install, Sign in) and a safety note about checking the SHA-256 checksum.
- States: **Default**; **QR Code Modal** (dimmed overlay, centered modal with QR, helper text, Close); **Unavailable Build** (amber banner "The latest build is temporarily unavailable", older release `v0.9.0` and a **Download Older APK** button).

### 4.3 Roles `/roles`
- Five role cards, each with a Sign-in method, a **Can** list and a **Cannot** list.
- **One Team, one Area** geo-routing explainer (Report → Area → Team) with rules: each Team is paired with exactly one Area; a report goes to the active Area that covers its location using distance; a cancelled assignment is re-routed; a Team needs at least one cleaner before activation.
- **Before and After proof loop**: Before photo → Dispatched → AFTER photo → Operations review → RESOLVED, plus a rework note.
- **AI and geo-routing**: the 5 classes, the severity bar (LOW 0–2.4, MEDIUM 2.5–4.9, HIGH 5.0–7.4, CRITICAL 7.5–10), the priority set (LOW, NORMAL, HIGH, URGENT) and the **PENDING_AI** fallback card.
- **Tickets** table: `REPORT_ISSUE` (raised by Citizens, handled by the Operations Manager who can escalate to the Company Manager) and `GENERAL_APP_FEEDBACK` (raised by Field Crew, Company Manager and Operations Manager, handled by the Platform Admin).
- Closing navy CTA band.

### 4.4 Partners `/partners`
- Lifecycle: **1 Submit a Company Application** (`PENDING_APPROVAL`) → **2 Platform Admin reviews and provisions** (`ACTIVE`, unique Staff Invite Code) → **3 Company Setup Mode**. A highlighted strip lists the Setup Mode steps: Create Teams, Set coverage radius, Approve staff, Activate Teams.
- Application status cards: **Pending Review**, **Approved**, **Rejected**, **Withdrawn**.
- "What you will need" checklist and a "Staff join with your invite code" card (slots per role; pending and active staff both use a slot).
- Final CTA: **Get the App to Apply** (applications are submitted in the Android app, not on the website).

### 4.5 Support `/support`
- Header, left topic list (desktop), accordion FAQ in four categories: Permissions and privacy, Sign-in, Companies, Reports and proof. Six questions cover location and camera permissions, Google sign-in for Citizens only, rejected vs withdrawn application, Staff Invite Code slots, proof rework, and Pending AI Analysis. The first item is expanded by default.
- Contact form: Name, Email, Topic (General Question, Company Onboarding, Bug Report, Data & Privacy), Message, **Send Message**.
- Form states (separate frames, cropped to the form section): **Default** (inside the page frame), **Focused** (orange 2 px ring and caret), **Validation Error** (red outline, icon and helper text: "Enter a valid email address", "Select a topic", "Message is required"), **Submitting** (inputs disabled, button disabled with "Sending…"), **Sent Confirmation** (green banner "Message sent").
- The contact form is **frontend/proposed only**: no backend endpoint exists for it. It is a static form until a contact endpoint is defined.

### 4.6 Privacy Policy `/privacy` and 4.7 Terms of Service `/terms`
- Layout: 760 px reading column plus a sticky "On this page" table of contents (260 px, desktop). On mobile the table of contents is a collapsed card above the content.
- Header: eyebrow "Legal", title, subtitle, and an amber **Effective date: `{{EFFECTIVE_DATE}}`** placeholder pill.
- Privacy sections: Overview; Information we collect (`fullName`, email, optional phone, Google ID token); Location and photos (latitude, longitude, address text; private storage with time-limited signed links per ADR-003; immutable audit trail per ADR-004); Automated AI waste classification; How we use your information; Who can see your information; Account deletion and anonymization (`DELETE /api/v1/users/me`); Contact; Changes to this policy.
- Terms sections: Acceptance; Accounts and roles; Acceptable citizen reporting; Photo authenticity; Company and staff approval and moderation (Platform Admin approval, `PENDING_APPROVAL`, `SUSPENDED`); Proof review rules; AI results; Liability disclaimer; Changes and contact.

### 4.8 404 `/404`
Centered branded "4 [logo mark] 4", title "Page not found", one line of help text, buttons **Back to Home** (primary) and **Download App** (secondary), full navbar and footer.

## 5. Components (Landing Web)

The components page holds one sheet per element: Navbar Desktop, Navbar Mobile, Mobile Drawer, Footer Desktop, Footer Mobile, Buttons (7 states), Role Tabs (Citizen active, Company Manager active), FAQ Accordion (collapsed, expanded, mobile), Form Inputs (default, focused, error, disabled, select, textarea), Banners (amber, success, error), Download QR Modal (desktop and mobile).

## 6. Interaction and prototype notes
- Navigation links, footer links and the logo navigate between pages. **Admin Console** and **Admin Web Console** are not wired because they point to a separate app.
- Hamburger opens the drawer; close returns to Home.
- Role tabs switch between the role-switcher frames. **Show QR Code** opens the modal frame; **Close** returns to the Download page.
- All prototype links resolve to existing frames.

## 7. Placeholders and contract notes
- `{{APK_SHA256_HASH}}`: real checksum is published with each release.
- QR code: placeholder pattern, replaced with the real download URL at release.
- `support@cleanops.example` and `{{EFFECTIVE_DATE}}`: placeholders to replace before release.
- Version `v1.0.0 (build 1)` comes from `pubspec.yaml`; Android 7.0 (API 24) from `build.gradle.kts`; "about 70 MB" is an estimate.
- No backend endpoints were invented. The only API mentioned is `DELETE /api/v1/users/me` (Citizen soft delete with anonymization), which already exists.
- Tickets (verified against `TicketController` and the role specs): `REPORT_ISSUE` is raised by a Citizen about one of their reports, handled by the Operations Manager of the Area, who can escalate it to the Company Manager. `GENERAL_APP_FEEDBACK` has no report link, can be raised by any signed-in role (Citizens, Field Crew, Company Manager, Operations Manager) and is handled only by the Platform Admin.
- ADR references: the Privacy Policy cites ADR-003 (private storage, time-limited signed URLs) and ADR-004 (immutable audit trail) as the task requires; the ADR files under `docs/architecture/decisions/` carry those titles. The backend issues a signed upload grant (`POST /storage/upload-grant`) but the bucket rules and audit table are not visible in the repository, so confirm those two sentences with the backend owner before release.

## 8. Accessibility
- Text contrast meets WCAG AA: navy on orange 6.2:1, body `#4B5563` on Canvas above 7:1, orange links use `#B85A0C`.
- Inputs are 52 px high and primary buttons 48–56 px high.
- Error states use an icon and text, not colour alone.
