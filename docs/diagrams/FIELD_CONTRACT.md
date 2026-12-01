# CleanOps — Screen-to-API-to-Database Field Contract

**Purpose:** Single Source of Truth so **UI/UX, Flutter, Backend, and DB** agree on every input field, validation rule, API JSON key, and PostgreSQL column before implementation.

**Final Architecture Rules:**
1. **3 Dashboards + 3 Signup Flows in Term 1:** Citizens, Operators, and Team Members each have a dedicated signup screen (`Citizen` → immediately `ACTIVE`; `Operator` and `Team Member` → saved cleanly as `PENDING_APPROVAL` so no submission flow is cut off). Demo Operator & Team accounts are pre-activated (`ACTIVE`) for Term 1 Gate testing.
2. **Term 2 Expansion:** In-app **Admin Review Dashboard** (approve/reject companies, email notifications, team/company analytics) and **Operator Crew Approval UI**.
3. **Media Flow (Firebase URLs Only):** Flutter uploads photos directly to **Firebase Storage**, gets an HTTPS download URL, and sends `imageUrl` / `afterImageUrl` to Spring Boot. Spring Boot saves the URL in PostgreSQL `images` and passes `{"image_url": "..."}` to FastAPI AI (`POST /api/v1/detect-url`).

---

## 1A. Citizen Signup Screen (`POST /api/v1/auth/signup`) — `ACTIVE` Immediately
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Full Name | Yes | `name` | Non-blank, max 255 chars | `users.name` |
| Email | Yes | `email` | Valid email, trimmed & lowercased, unique (`409` on duplicate) | `users.email` |
| Password | Yes | `password` | Min 8 chars; hashed via BCrypt on server | `users.password_hash` |
| *(Server Forced)* | Server | `user.role`, `accountStatus` | Forced `CITIZEN` and `ACTIVE` | `users.role`, `users.account_status` |

## 1B. Operator / Company Signup (`POST /api/v1/auth/signup/operator`) — Saved as `PENDING_APPROVAL`
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Manager Name | Yes | `name` | Non-blank, max 255 | `users.name` |
| Work Email | Yes | `email` | Valid unique email | `users.email` |
| Password | Yes | `password` | Min 8 chars (BCrypt) | `users.password_hash` |
| Contact Phone | Yes | `phone` | Valid phone string | `users.phone` |
| Company Name | Yes | `companyName` | Non-blank, max 180 | `companies.name` |
| Service Area | Yes | `serviceArea` | Non-blank, max 150 | `companies.service_area` |
| *(Server Set)* | Auto | `accountStatus` | Saved `PENDING_APPROVAL` (`202 Accepted` confirmation screen) | `users.account_status`, `companies.status` |

## 1C. Team Member Signup (`POST /api/v1/auth/signup/team-member`) — Saved as `PENDING_APPROVAL`
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Full Name | Yes | `name` | Non-blank, max 255 | `users.name` |
| Email | Yes | `email` | Valid unique email | `users.email` |
| Password | Yes | `password` | Min 8 chars (BCrypt) | `users.password_hash` |
| Phone | Yes | `phone` | Valid phone string | `users.phone` |
| Company Code | Yes | `companyCode` | Must match an approved `companies.invite_code` | `users.company_id` (`PENDING_APPROVAL`) |

## 2. Shared Login Screen (`POST /api/v1/auth/login`) — All Roles
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Email | Yes | `email` | Non-blank, trimmed & lowercased | `users.email` |
| Password | Yes | `password` | Verified against `password_hash` (`401` on mismatch; `403` if `PENDING_APPROVAL` / `REJECTED`) | `users.password_hash`, `users.account_status` |

## 3. Citizen Create Report Screen (`POST /api/v1/reports` — Role: `CITIZEN`)
*Flutter uploads photo to Firebase Storage first, then sends JSON with `imageUrl`.*

| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Waste Photo | Yes | `imageUrl` | Valid HTTPS Firebase Storage URL | `images.storage_url` (`type='BEFORE'`) |
| GPS Latitude | Yes | `latitude` | Double in `[-90.0, 90.0]` | `reports.latitude` |
| GPS Longitude | Yes | `longitude` | Double in `[-180.0, 180.0]` | `reports.longitude` |
| Notes (Optional) | No | `description` | Optional text, max 1000 chars | `reports.description` |
| *(AI Auto-Filled)* | Auto | `severity.*`, `dominantClass` | Returned by AI `/api/v1/detect-url`; fallback `PENDING_AI` if AI down | `reports.severity_score`, `severity_level`, `dominant_class`, `category_id` |

## 4. Operator Dispatch Modal (`POST /api/v1/reports/{id}/assign` — Role: `OPERATOR`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Cleaning Team | Yes | `teamId` | Must reference existing `cleaning_teams.id` | `assignments.team_id` |
| Dispatch Note | No | `note` | Optional instructions for field crew | `assignments.note` & `status_history.note` |
| *(Server Auto)* | Auto | `assignedBy`, `assignedAt` | Operator UUID from JWT + `NOW()` | `assignments.assigned_by`, `assigned_at` |

## 5. Field Team Handle & Solve Screens (Role: `TEAM_MEMBER` / `OPERATOR`)
### Start Work (`POST /api/v1/reports/{id}/handle`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Status Note | No | `note` | Valid only when status is `ANALYZED` / `PENDING_AI` (`409` otherwise) | `reports.current_status = 'IN_PROGRESS'`, `status_history.note` |

### Resolve With Proof (`POST /api/v1/reports/{id}/resolve`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| After Cleanup Photo | Yes | `afterImageUrl` | Mandatory HTTPS Firebase Storage proof URL | `images.storage_url` (`type='AFTER'`) |
| Completion Note | No | `note` | Optional crew remarks | `status_history.note`, `assignments.completed_at`, `reports.current_status = 'RESOLVED'` |

---

## 6. Term 2 Admin Approval Endpoint (`POST /api/v1/admin/companies/{id}/decision` — Role: `ADMIN`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Decision | Yes | `decision` | `APPROVE` \| `REJECT` | `companies.status`, `users.account_status` |
| Rejection Reason | If REJECT | `rejectionReason` | Mandatory when `decision=REJECT` | `companies.rejection_reason` |
