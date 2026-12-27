# CleanOps Term 1 Happy-Path Test Matrix

Use this checklist during the **Term 1 QA & Stabilization Phase**. Whenever a check fails, click **New Issue → Bug Report (Test IO Style)**, reference the **Case ID** (e.g., `CIT-03`), attach screenshot/video evidence, and link the issue number in the `Linked Bug(s)` column below.

---

## 1. Authentication & Role Routing (`AUTH`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| AUTH-01 | Citizen email signup | Account created, JWT persisted, lands on Citizen Home | [ ] | |
| AUTH-02 | Login with valid Citizen credentials | Authenticated and routed to Citizen dashboard | [ ] | |
| AUTH-03 | Login with valid Company Manager credentials | Routed to Company Manager dashboard | [ ] | |
| AUTH-04 | Login with valid Operations Manager credentials | Routed to Operations Manager dashboard | [ ] | |
| AUTH-05 | Login with valid Team Member credentials | Routed to Team Member dashboard | [ ] | |
| AUTH-06 | Logout from any role | JWT cleared, cannot navigate back to protected screens | [ ] | |
| AUTH-07 | Pending Company / Staff login gate | Displays pending status gate (no crash or blank screen) | [ ] | |

---

## 2. Citizen Flow (`CIT`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| CIT-01 | Grant location permission on Report screen | Real GPS coordinates fetched automatically | [ ] | |
| CIT-02 | Open map picker & select custom trash location | Selected pin updates report lat/lng accurately | [ ] | |
| CIT-03 | Capture photo with Camera & pick from Gallery | Real camera/gallery opens and attaches selected image | [ ] | |
| CIT-04 | Submit report inside active service area | Report created, AI severity assessed, status set cleanly | [ ] | |
| CIT-05 | Submit report outside active service area | Clear user-friendly message (no unhandled error) | [ ] | |
| CIT-06 | View My Reports list & report details | Status, image, severity, location, and updates display | [ ] | |
| CIT-07 | View Profile & edit user info | Changes persist after reload / restart | [ ] | |

---

## 3. Company Manager Flow (`CM`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| CM-01 | Register a new company with region/radius map | Company submitted with valid center lat/lng & radius | [ ] | |
| CM-02 | Create a field team and assign service area | Team & service area saved with `is_active = true` | [ ] | |
| CM-03 | Invite / approve Operations Manager & Team Member | Staff linked to company/team with correct active role | [ ] | |
| CM-04 | View incoming reports within company coverage | Reports appear in list with full details & images | [ ] | |
| CM-05 | Assign report to an active team covering that area | Assignment action succeeds and updates report status | [ ] | |

---

## 4. Operations Manager Flow (`OM`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| OM-01 | View unassigned / assigned reports in company | Only company-scoped reports shown with accurate status | [ ] | |
| OM-02 | Dispatch / reassign task to field team | Team receives task and status transitions properly | [ ] | |
| OM-03 | Review completed cleanup proof from Team Member | Before/after photos load and approve/reject works | [ ] | |

---

## 5. Team Member / Field Cleaner Flow (`TM`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| TM-01 | View assigned cleanup tasks | Assigned tasks appear with location & photo | [ ] | |
| TM-02 | Start task / update progress status | Status transition persists on backend and other roles | [ ] | |
| TM-03 | Upload cleanup proof photo & mark complete | Proof uploaded, report transitions to verification/resolved | [ ] | |

---

## 6. AI Pipeline & Backend Integration (`AI`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| AI-01 | Valid trash image analyzed via `/api/v1/detect` | Returns detections, bounding boxes, and severity score | [ ] | |
| AI-02 | Citizen sees resolved AI severity on submitted report | UI displays accurate score/priority matching backend | [ ] | |
| AI-03 | Non-trash / empty image handled gracefully | Clear low/none detection response (no 500 error) | [ ] | |

---

## 7. Platform Admin (`ADM`)
| ID | Scenario | Expected Result | Status | Linked Bug(s) |
|---|---|---|---|---|
| ADM-01 | Approve / reject pending company registration | Company & manager status updated; active areas enabled | [ ] | |
| ADM-02 | View system users / companies / reports | Accurate counts, filters, and RBAC protection | [ ] | |
