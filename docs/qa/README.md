# CleanOps QA & Bug Documentation Standard (Test IO Style)

This directory is the **official testing, bug-tracking, and fix-verification documentation** for the CleanOps Graduation Project (**Term 1 Defense Readiness**).

During the Term 1 stabilization freeze, every defect found while testing the end-to-end happy path is logged as a structured **GitHub Issue** using our [Bug Report (Test IO Style)](../../.github/ISSUE_TEMPLATE/bug_report.yml) form and tracked inside the **CleanOps QA Bug Tracker** GitHub Project.

---

## 1. Why GitHub Issues + GitHub Projects?
- **Single source of truth** right next to code, PRs, and CI runs.
- **Native attachments**: Drag-and-drop screenshots (`.png`/`.jpg`), screen recordings (`.mp4`), and log snippets directly into each bug ticket.
- **Full filterable table & Kanban board**: Filter all bugs by **Severity**, **Type**, **Role**, **Layer**, **Status**, and **Owner**.
- **Academic traceability**: Every fix PR links directly with `Fixes #<issue-number>`, automatically moving the bug to **Retest** / closing the loop for the defense report.

---

## 2. Bug Type Taxonomy (Test IO Style)

| Label | Type | Description | Example |
|---|---|---|---|
| `type:functional` | **Functional** | Logic, flow, button, API, or database behavior fails | Report inside active team radius returns "area not served" |
| `type:visual` | **Visual** | Layout overflow, alignment, contrast, icon, or clipping defect | Bottom sheet button overflows on small Android screens |
| `type:content` | **Content** | Wrong/missing text, typo, wrong label, or untranslated string | App launcher label shows `clean_ops` instead of `CleanOps` |
| `type:crash` | **Crash** | App crash, freeze, white/red error screen, or unhandled exception | Tapping back button throws `GoError` on empty route stack |
| `type:performance` | **Performance** | Slow response, lag, timeout, or excessive resource usage | Map picker lags or AI detection call times out |

---

## 3. Severity Levels

| Label | Severity | Criteria | Action |
|---|---|---|---|
| `severity:critical` | **Critical** | Blocks the core happy path, crashes app, loses data, or exposes a security flaw | Fix immediately before any demo |
| `severity:high` | **High** | Major feature broken with no easy workaround | Fix in current QA stabilization sprint |
| `severity:medium` | **Medium** | Partial malfunction or defect with a reasonable workaround | Fix after Critical & High |
| `severity:low` | **Low** | Minor cosmetic polish or non-blocking text defect | Fix if time permits or defer to Term 2 |

---

## 4. Bug Lifecycle Workflow

```text
Triage  -->  Ready to Fix  -->  In Progress  -->  Retest  -->  Verified (Closed)
                                       \
                                        -->  Deferred to Term 2 (qa:deferred-term2)
```

1. **Triage (`qa:triage`)**: Newly created issue using the structured form. Needs confirmation of reproducibility, severity, and Term 1 vs Term 2 scope.
2. **Ready to Fix (`qa:ready-to-fix`)**: Confirmed bug, labeled with `type:*`, `severity:*`, `role:*`, and layer (`Flutter` / `Backend` / `Ai` / `Security`), assigned to an owner.
3. **In Progress (`qa:in-progress`)**: Owner is working on a fix branch.
4. **Retest (`qa:retest`)**: Fix PR is merged (`Fixes #<id>`). Tester re-runs the exact steps on a fresh build and posts verification evidence (screenshot/video or test output).
5. **Verified (`qa:verified`)**: Confirmed fixed; issue is closed with a short verification comment.
6. **Deferred to Term 2 (`qa:deferred-term2`)**: Alternative path or non-blocking enhancement logged cleanly for Term 2 without delaying Term 1 freeze.

---

## 5. Required Bug Report Sections
Every issue submitted via **New Issue → Bug Report (Test IO Style)** captures:
1. **Title**: `[BUG] [Area/Role] Concise defect summary`
2. **Bug Type**: `Functional` / `Visual` / `Content` / `Crash` / `Performance`
3. **Severity**: `Critical` / `High` / `Medium` / `Low`
4. **Affected Role & Platform Layer**
5. **Where It Happens**: Exact screen, route, or API endpoint
6. **Environment & Build**: APK version/date, device/OS, API target, test account
7. **Steps to Reproduce**: Numbered steps from start to bug
8. **Actual Result** vs **Expected Result**
9. **Attachments**: Screenshot(s), screen recording(s), and/or error logs
10. **Scope Decision**: Term 1 happy-path fix vs Term 2 deferred

---

## 6. Attachment Guidelines
- **Visual / Content bugs**: Annotated screenshot showing the exact area (full screen, not overly cropped).
- **Functional / Crash bugs**: Short screen recording (`.mp4`, 10–30s) or sequential screenshots showing steps → failure, plus API/console error text when available.
- **Security / Privacy**: Never upload real passwords, private keys, JWT tokens, or personal data in public issues. Redact tokens before attaching logs.

---

## 7. Quick Links
- [Term 1 Happy-Path Test Matrix](./TERM1_TEST_MATRIX.md)
- [AI ↔ Backend Contract Report](./ai_backend_contract_report.md)
- [AI Real-Street Benchmark](./ai_real_street_benchmark.md)
