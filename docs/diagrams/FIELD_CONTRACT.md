# CleanOps V1 — Screen-to-API-to-Database Field Contract

**Purpose:** Single Source of Truth so **UI/UX, Flutter, Backend, and DB** agree on every single input field, validation rule, API JSON key, and PostgreSQL column before implementation.

**Design Rules:**
1. **Minimal Signup Friction:** Citizens only enter `name`, `email`, and `password`. No home `address` (reports use GPS), and `phone` is optional for staff coordination only.
2. **No Orphan Fields:** Every DB column has a documented UI screen, AI service, or server producer.
3. **3-Role Linkage:** `TEAM_MEMBER` accounts carry `users.team_id` linking them to a `cleaning_teams` row and operational area; Operators dispatch with `assignments.note` and Crews report progress/completion in `status_history.note`.

---

## 1. Signup Screen (`POST /api/v1/auth/signup`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Full Name | Yes | `name` | Non-blank, max 255 chars | `users.name` |
| Email | Yes | `email` | Valid email, trimmed & lowercased, unique (`409` on duplicate) | `users.email` |
| Password | Yes | `password` | Min 8 chars; hashed via BCrypt on server (never stored/logged plain) | `users.password_hash` |
| *(Not in UI)* | Server | `user.role` | Forced `"CITIZEN"` on signup (client role ignored) | `users.role` |

## 2. Login Screen (`POST /api/v1/auth/login`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Email | Yes | `email` | Non-blank, trimmed & lowercased | `users.email` |
| Password | Yes | `password` | Verified against `password_hash` (`401` generic error on mismatch) | `users.password_hash` |

**Response (`200` / `201`):**
```json
{
  "accessToken": "<jwt>",
  "tokenType": "Bearer",
  "expiresIn": 3600,
  "user": {
    "id": "uuid",
    "name": "Jane Doe",
    "email": "jane@cleanops.org",
    "role": "CITIZEN",
    "teamId": null
  }
}
```

## 3. Create Report Screen (`POST /api/v1/reports` — Role: `CITIZEN`)
*Sent as `multipart/form-data` with Bearer JWT so Spring Boot stores the photo securely via Object Storage and calls AI.*

| UI Input | Required | Form / Part Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Waste Photo | Yes | `image` (file) | `image/jpeg`, `image/png`, `image/webp` ≤ 10 MB | `images.storage_url` (`type='BEFORE'`) |
| GPS Latitude | Yes | `latitude` | Double in `[-90.0, 90.0]` | `reports.latitude` |
| GPS Longitude | Yes | `longitude` | Double in `[-180.0, 180.0]` | `reports.longitude` |
| Description / Note | No | `description` | Optional text, max 1000 chars | `reports.description` |
| *(AI Output)* | Auto | `severityScore`, `severityLevel`, `dominantClass` | Returned by AI `/api/v1/detect`; fallback `PENDING_AI` if AI down | `reports.severity_score`, `severity_level`, `dominant_class`, `category_id` |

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

### Resolve With Proof (`POST /api/v1/reports/{id}/resolve`, `multipart/form-data`)
| UI Input | Required | Form / Part Key | Validation Rule | DB Column |
|---|---|---|---|---|
| After Cleanup Photo | Yes | `afterImage` (file) | Mandatory completion proof (`image/*` ≤ 10 MB) | `images.storage_url` (`type='AFTER'`) |
| Completion Note | No | `note` | Optional crew remarks | `status_history.note`, `assignments.completed_at`, `reports.current_status = 'RESOLVED'` |

---

## 6. Term 2 Onboarding & Approval Contracts (Planned Expansion)
*Designed now so Term 1 database & auth remain forward-compatible; UI & approval endpoints ship in Term 2.*

### Operator / Company Application (`POST /api/v1/auth/signup/operator`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Manager Name | Yes | `name` | Non-blank, max 255 | `users.name` |
| Work Email | Yes | `email` | Unique email | `users.email` |
| Password | Yes | `password` | Min 8 chars (BCrypt) | `users.password_hash` |
| Contact Phone | Yes | `phone` | Valid phone | `users.phone` |
| Company Name | Yes | `companyName` | Non-blank, max 180 | `companies.name` |
| Service Area | Yes | `serviceArea` | Non-blank, max 150 | `companies.service_area` |
| *(Server Set)* | Auto | `accountStatus` | `PENDING_APPROVAL` until Admin approves | `users.account_status`, `companies.status` |

### Admin Company Review (`POST /api/v1/admin/companies/{id}/decision` — Role: `ADMIN`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Decision | Yes | `decision` | `APPROVE` \| `REJECT` | `companies.status`, `users.account_status` |
| Rejection Reason | If REJECT | `rejectionReason` | Mandatory when `decision=REJECT` | `companies.rejection_reason` |

### Team Member Crew Join (`POST /api/v1/auth/signup/team-member`)
| UI Input | Required | API JSON Key | Validation Rule | DB Column |
|---|---|---|---|---|
| Name, Email, Password, Phone | Yes | `name, email, password, phone` | Standard user rules | `users.*` |
| Company Invite Code | Yes | `companyCode` | Must match approved `companies.invite_code` | `users.company_id` (`PENDING_APPROVAL` until Operator assigns `team_id`) |
