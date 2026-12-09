-- =============================================================================
-- CleanOps LLD Step 11 — Physical PostgreSQL Schema (12 Tables, 115 Columns)
-- Matches: CleanOps_HLD/04_Data_Modeling/Logical_Data_Dictionary.docx (90 attrs)
-- Strategy: Unified UUID PKs, VARCHAR + CHECK states/enums, strict 3NF FKs
-- PostgreSQL Target: PostgreSQL 15+ (pgcrypto gen_random_uuid)
-- =============================================================================

BEGIN;

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- -----------------------------------------------------------------------------
-- 1. USERS (Unified Role Supertype + Soft-Delete PII Anonymization)
--    Circular company_id / team_id FKs added via ALTER TABLE after companies/teams.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.users (
    id             UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name      VARCHAR(150) NOT NULL,
    email          VARCHAR(255) NOT NULL UNIQUE,
    password_hash  VARCHAR(255),
    auth_provider  VARCHAR(20)  NOT NULL DEFAULT 'LOCAL'
        CHECK (auth_provider IN ('LOCAL', 'GOOGLE')),
    google_id      VARCHAR(255) UNIQUE,
    phone          VARCHAR(30),
    role           VARCHAR(30)  NOT NULL
        CHECK (role IN ('CITIZEN', 'COMPANY_MANAGER', 'OPERATIONS_MANAGER', 'TEAM_MEMBER', 'PLATFORM_ADMIN')),
    account_status VARCHAR(30)  NOT NULL DEFAULT 'ACTIVE'
        CHECK (account_status IN ('PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'SUSPENDED', 'DELETED')),
    approved_at    TIMESTAMPTZ,
    company_id     UUID,
    team_id        UUID,
    CONSTRAINT chk_users_google_citizen_only
        CHECK ((auth_provider = 'LOCAL') OR (role = 'CITIZEN')),
    CONSTRAINT chk_users_credentials
        CHECK (
            (account_status = 'DELETED')
            OR (auth_provider = 'GOOGLE' AND google_id IS NOT NULL)
            OR (auth_provider = 'LOCAL'  AND password_hash IS NOT NULL)
        ),
    CONSTRAINT chk_users_team_member_only
        CHECK ((team_id IS NULL) OR (role = 'TEAM_MEMBER'))
);

CREATE INDEX IF NOT EXISTS idx_users_role_status ON public.users(role, account_status);
CREATE INDEX IF NOT EXISTS idx_users_company_id  ON public.users(company_id) WHERE company_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_users_team_id     ON public.users(team_id)    WHERE team_id IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 2. APPLICATIONS (Company Registration Applications + Withdrawal / Rejection)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.applications (
    id                   UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    applicant_user_id    UUID         NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    reviewed_by          UUID         REFERENCES public.users(id) ON DELETE RESTRICT,
    company_name         VARCHAR(180) NOT NULL,
    region_name          VARCHAR(120) NOT NULL,
    headquarters_address VARCHAR(255),
    description          TEXT,
    registration_no      VARCHAR(100),
    contact_email        VARCHAR(255) NOT NULL,
    contact_phone        VARCHAR(30),
    max_ops_managers     INTEGER      NOT NULL CHECK (max_ops_managers >= 1),
    max_team_members     INTEGER      NOT NULL CHECK (max_team_members >= 1),
    status               VARCHAR(20)  NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED', 'WITHDRAWN')),
    rejection_reason     TEXT,
    submitted_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    reviewed_at          TIMESTAMPTZ,
    CONSTRAINT chk_applications_rejection_reason
        CHECK ((status <> 'REJECTED') OR (rejection_reason IS NOT NULL AND LENGTH(TRIM(rejection_reason)) > 0)),
    CONSTRAINT chk_applications_review_audit
        CHECK ((status NOT IN ('APPROVED', 'REJECTED')) OR (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)),
    CONSTRAINT chk_applications_reviewed_after_submitted
        CHECK (reviewed_at IS NULL OR reviewed_at >= submitted_at)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_applications_pending_applicant
    ON public.applications(applicant_user_id)
    WHERE status = 'PENDING';
CREATE INDEX IF NOT EXISTS idx_applications_status_submitted
    ON public.applications(status, submitted_at DESC);

-- -----------------------------------------------------------------------------
-- 3. COMPANIES (Approved Tenant Organization, InviteCode & Capacity Limits)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.companies (
    id                   UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    application_id       UUID         NOT NULL UNIQUE REFERENCES public.applications(id) ON DELETE RESTRICT,
    manager_user_id      UUID         NOT NULL UNIQUE REFERENCES public.users(id) ON DELETE RESTRICT,
    name                 VARCHAR(180) NOT NULL UNIQUE,
    region_name          VARCHAR(120) NOT NULL,
    headquarters_address VARCHAR(255),
    description          TEXT,
    registration_no      VARCHAR(100),
    contact_email        VARCHAR(255) NOT NULL,
    contact_phone        VARCHAR(30),
    invite_code          VARCHAR(32)  NOT NULL UNIQUE,
    max_ops_managers     INTEGER      NOT NULL CHECK (max_ops_managers >= 1),
    max_team_members     INTEGER      NOT NULL CHECK (max_team_members >= 1),
    active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_companies_active ON public.companies(active) WHERE active = TRUE;

-- -----------------------------------------------------------------------------
-- 4. TEAMS (Led 1:1 by Operations Manager; >= 1 Cleaner Required Before Active=TRUE)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.teams (
    id             UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id     UUID         NOT NULL REFERENCES public.companies(id) ON DELETE RESTRICT,
    ops_manager_id UUID         NOT NULL UNIQUE REFERENCES public.users(id) ON DELETE RESTRICT,
    name           VARCHAR(150) NOT NULL,
    max_members    INTEGER      CHECK (max_members IS NULL OR max_members >= 1),
    active         BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_teams_company_name UNIQUE (company_id, name)
);

CREATE INDEX IF NOT EXISTS idx_teams_company_active ON public.teams(company_id, active);

-- Wire deferred circular staff scope FKs on public.users
ALTER TABLE public.users
    ADD CONSTRAINT fk_users_company FOREIGN KEY (company_id) REFERENCES public.companies(id) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_users_team    FOREIGN KEY (team_id)    REFERENCES public.teams(id)     ON DELETE SET NULL;

-- -----------------------------------------------------------------------------
-- 5. AREAS (Geographic Zone Inside Company Region Paired 1:1 With Team)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.areas (
    id                 UUID             PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id         UUID             NOT NULL REFERENCES public.companies(id) ON DELETE RESTRICT,
    team_id            UUID             NOT NULL UNIQUE REFERENCES public.teams(id) ON DELETE RESTRICT,
    name               VARCHAR(150)     NOT NULL,
    zone_code          VARCHAR(40),
    center_latitude    DOUBLE PRECISION NOT NULL CHECK (center_latitude BETWEEN -90 AND 90),
    center_longitude   DOUBLE PRECISION NOT NULL CHECK (center_longitude BETWEEN -180 AND 180),
    coverage_radius_km NUMERIC(8,3)     NOT NULL CHECK (coverage_radius_km > 0),
    description        TEXT,
    active             BOOLEAN          NOT NULL DEFAULT FALSE,
    CONSTRAINT uq_areas_company_name UNIQUE (company_id, name)
);

CREATE INDEX IF NOT EXISTS idx_areas_active_routing
    ON public.areas(active, center_latitude, center_longitude)
    WHERE active = TRUE;

-- -----------------------------------------------------------------------------
-- 6. LOCATIONS (Pinned Incident Location Routed to Serving/Closest Active Area)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.locations (
    id           UUID             PRIMARY KEY DEFAULT gen_random_uuid(),
    area_id      UUID             NOT NULL REFERENCES public.areas(id) ON DELETE RESTRICT,
    latitude     DOUBLE PRECISION NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude    DOUBLE PRECISION NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    address_text VARCHAR(255)
);

CREATE INDEX IF NOT EXISTS idx_locations_area_id ON public.locations(area_id);

-- -----------------------------------------------------------------------------
-- 7. CATEGORIES (Platform Waste Taxonomy Aligned With YOLOv8 Classes)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.categories (
    id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    active      BOOLEAN      NOT NULL DEFAULT TRUE
);

-- -----------------------------------------------------------------------------
-- 8. IMAGES (Citizen BEFORE Waste Photo URL Stored in Firebase Storage)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.images (
    id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    photo_url   TEXT        NOT NULL,
    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- -----------------------------------------------------------------------------
-- 9. REPORTS (Central Zero-Loss Waste Incident Entity)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.reports (
    id             UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    citizen_id     UUID         NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    location_id    UUID         NOT NULL UNIQUE REFERENCES public.locations(id) ON DELETE RESTRICT,
    image_id       UUID         NOT NULL UNIQUE REFERENCES public.images(id) ON DELETE RESTRICT,
    category_id    UUID         REFERENCES public.categories(id) ON DELETE RESTRICT,
    description    TEXT,
    status         VARCHAR(30)  NOT NULL DEFAULT 'SUBMITTED'
        CHECK (status IN (
            'SUBMITTED', 'ANALYZED', 'PENDING_AI', 'ASSIGNED',
            'IN_PROGRESS', 'PENDING_REVIEW', 'RESOLVED', 'REOPENED', 'CANCELLED'
        )),
    severity_score NUMERIC(4,2) CHECK (severity_score IS NULL OR (severity_score >= 0 AND severity_score <= 10)),
    severity_level VARCHAR(20)  CHECK (severity_level IS NULL OR severity_level IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    priority       VARCHAR(20)  CHECK (priority IS NULL OR priority IN ('LOW', 'NORMAL', 'HIGH', 'URGENT')),
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    resolved_at    TIMESTAMPTZ,
    CONSTRAINT chk_reports_pending_ai_nullable
        CHECK (
            (status <> 'PENDING_AI')
            OR (category_id IS NULL AND severity_score IS NULL AND severity_level IS NULL AND priority IS NULL)
        ),
    CONSTRAINT chk_reports_resolved_after_created
        CHECK (resolved_at IS NULL OR resolved_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_reports_citizen_created ON public.reports(citizen_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_reports_status_priority ON public.reports(status, priority, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_reports_pending_ai      ON public.reports(created_at ASC) WHERE status = 'PENDING_AI';

-- -----------------------------------------------------------------------------
-- 10. ASSIGNMENTS (Dispatch Cycles; One Active Assignment Per Report Guarded)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.assignments (
    id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    report_id      UUID        NOT NULL REFERENCES public.reports(id) ON DELETE RESTRICT,
    team_id        UUID        NOT NULL REFERENCES public.teams(id) ON DELETE RESTRICT,
    ops_manager_id UUID        NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    status         VARCHAR(30) NOT NULL DEFAULT 'ASSIGNED'
        CHECK (status IN ('ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW', 'COMPLETED', 'CANCELLED')),
    instructions   TEXT,
    assigned_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    started_at     TIMESTAMPTZ,
    completed_at   TIMESTAMPTZ,
    CONSTRAINT uq_assignments_id_report UNIQUE (id, report_id),
    CONSTRAINT chk_assignments_started_after_assigned
        CHECK (started_at IS NULL OR started_at >= assigned_at),
    CONSTRAINT chk_assignments_completed_after_assigned
        CHECK (completed_at IS NULL OR completed_at >= assigned_at)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_active_assignment_per_report
    ON public.assignments(report_id)
    WHERE status IN ('ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW');
CREATE INDEX IF NOT EXISTS idx_assignments_team_status
    ON public.assignments(team_id, status, assigned_at DESC);

-- -----------------------------------------------------------------------------
-- 11. PROOFS (AFTER Cleanup Proof Photo Linked Directly to Assignment & Report)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.proofs (
    id               UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    assignment_id    UUID        NOT NULL REFERENCES public.assignments(id) ON DELETE RESTRICT,
    report_id        UUID        NOT NULL REFERENCES public.reports(id) ON DELETE RESTRICT,
    submitted_by     UUID        NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    reviewed_by      UUID        REFERENCES public.users(id) ON DELETE RESTRICT,
    photo_url        TEXT        NOT NULL,
    completion_notes TEXT,
    review_status    VARCHAR(20) NOT NULL DEFAULT 'PENDING'
        CHECK (review_status IN ('PENDING', 'APPROVED', 'REJECTED')),
    review_notes     TEXT,
    submitted_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reviewed_at      TIMESTAMPTZ,
    CONSTRAINT fk_proofs_assignment_report_match
        FOREIGN KEY (assignment_id, report_id) REFERENCES public.assignments(id, report_id) ON DELETE RESTRICT,
    CONSTRAINT chk_proofs_review_audit
        CHECK (
            (review_status = 'PENDING' AND reviewed_by IS NULL AND reviewed_at IS NULL)
            OR (review_status IN ('APPROVED', 'REJECTED') AND reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
        ),
    CONSTRAINT chk_proofs_reviewed_after_submitted
        CHECK (reviewed_at IS NULL OR reviewed_at >= submitted_at)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_pending_proof_per_assignment
    ON public.proofs(assignment_id)
    WHERE review_status = 'PENDING';
CREATE INDEX IF NOT EXISTS idx_proofs_report_id ON public.proofs(report_id, submitted_at DESC);

-- -----------------------------------------------------------------------------
-- 12. TICKETS (Dual-Track: REPORT_ISSUE -> Company | GENERAL_APP_FEEDBACK -> Admin)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.tickets (
    id              UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    created_by      UUID         NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    report_id       UUID         REFERENCES public.reports(id) ON DELETE RESTRICT,
    reviewed_by     UUID         REFERENCES public.users(id) ON DELETE RESTRICT,
    ticket_type     VARCHAR(30)  NOT NULL
        CHECK (ticket_type IN ('REPORT_ISSUE', 'GENERAL_APP_FEEDBACK')),
    subject         VARCHAR(200) NOT NULL,
    description     TEXT         NOT NULL,
    status          VARCHAR(20)  NOT NULL DEFAULT 'OPEN'
        CHECK (status IN ('OPEN', 'IN_REVIEW', 'ESCALATED', 'RESOLVED', 'CLOSED', 'CANCELLED')),
    resolution_note TEXT,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    resolved_at     TIMESTAMPTZ,
    CONSTRAINT chk_tickets_type_report_binding
        CHECK (
            (ticket_type = 'REPORT_ISSUE' AND report_id IS NOT NULL)
            OR (ticket_type = 'GENERAL_APP_FEEDBACK' AND report_id IS NULL)
        ),
    CONSTRAINT chk_tickets_escalate_report_only
        CHECK ((status <> 'ESCALATED') OR (ticket_type = 'REPORT_ISSUE')),
    CONSTRAINT chk_tickets_resolved_after_created
        CHECK (resolved_at IS NULL OR resolved_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_tickets_type_status  ON public.tickets(ticket_type, status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_tickets_report_id    ON public.tickets(report_id) WHERE report_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tickets_created_by   ON public.tickets(created_by, created_at DESC);

COMMIT;
