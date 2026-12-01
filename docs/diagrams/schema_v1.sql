-- =============================================================================
-- CleanOps — Authoritative PostgreSQL Schema (Term 1 + Term 2 Ready)
-- Aligned with: Flutter -> Firebase Storage (Image URLs Only) -> Spring Boot
--               -> PostgreSQL + FastAPI AI (/api/v1/detect-url)
-- Visual ERD:   docs/diagrams/erd-database-schema.svg
-- =============================================================================

BEGIN;

CREATE EXTENSION IF NOT EXISTS "pgcrypto";
-- Optional for spatial hotspot queries (Semester 2 / PostGIS-enabled Postgres):
-- CREATE EXTENSION IF NOT EXISTS postgis;

-- 1. COMPANIES (Term 1: stores pending Operator applications; Term 2: Admin review + analytics)
CREATE TABLE IF NOT EXISTS public.companies (
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name             VARCHAR(180) NOT NULL,
    service_area     VARCHAR(150) NOT NULL,
    invite_code      VARCHAR(32)  UNIQUE NOT NULL,
    status           VARCHAR(30)  NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
    reviewed_by      UUID,
    rejection_reason TEXT,
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- 2. CLEANING_TEAMS (Created before users so TEAM_MEMBER can reference team_id)
CREATE TABLE IF NOT EXISTS public.cleaning_teams (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    company_id BIGINT       REFERENCES public.companies(id) ON DELETE SET NULL,
    name       VARCHAR(150) NOT NULL,
    area       VARCHAR(150) NOT NULL,
    active     BOOLEAN      NOT NULL DEFAULT TRUE
);

-- 3. USERS (Term 1: Citizen signup ACTIVE + 3 signup submission endpoints; demo staff ACTIVE)
CREATE TABLE IF NOT EXISTS public.users (
    id             UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    name           VARCHAR(255) NOT NULL,
    email          VARCHAR(255) UNIQUE NOT NULL,
    password_hash  VARCHAR(255) NOT NULL,
    phone          VARCHAR(30),                                   -- Optional (staff coordination)
    role           VARCHAR(50)  NOT NULL DEFAULT 'CITIZEN',
    account_status VARCHAR(30)  NOT NULL DEFAULT 'ACTIVE',
    company_id     BIGINT       REFERENCES public.companies(id) ON DELETE SET NULL,
    team_id        BIGINT       REFERENCES public.cleaning_teams(id) ON DELETE SET NULL,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT check_user_role
        CHECK (role IN ('CITIZEN', 'TEAM_MEMBER', 'OPERATOR', 'ADMIN')),
    CONSTRAINT check_user_account_status
        CHECK (account_status IN ('ACTIVE', 'PENDING_APPROVAL', 'REJECTED'))
);

CREATE INDEX IF NOT EXISTS idx_users_email      ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_company_id ON public.users(company_id);
CREATE INDEX IF NOT EXISTS idx_users_team_id    ON public.users(team_id);

-- 4. CATEGORIES (Seeded to match the 5 trained YOLOv8n waste classes)
CREATE TABLE IF NOT EXISTS public.categories (
    id   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL
);

INSERT INTO public.categories (name) VALUES
    ('Plastic'),
    ('Paper/Cardboard'),
    ('Glass'),
    ('Metal'),
    ('Organic/Trash')
ON CONFLICT (name) DO NOTHING;

-- 5. REPORTS (Central table including AI analysis outputs from /api/v1/detect-url)
CREATE TABLE IF NOT EXISTS public.reports (
    id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id        UUID             NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
    category_id    BIGINT           REFERENCES public.categories(id) ON DELETE RESTRICT,
    latitude       DOUBLE PRECISION NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude      DOUBLE PRECISION NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    description    TEXT,
    severity_score NUMERIC(4,2)     CHECK (severity_score IS NULL OR (severity_score >= 0 AND severity_score <= 10)),
    severity_level VARCHAR(20)      CHECK (severity_level IS NULL OR severity_level IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    dominant_class VARCHAR(100),
    ai_status      VARCHAR(20)      NOT NULL DEFAULT 'PENDING' CHECK (ai_status IN ('PENDING', 'COMPLETED', 'FAILED')),
    report_flags   TEXT             DEFAULT '[]',
    current_status VARCHAR(30)      NOT NULL DEFAULT 'SUBMITTED',
    created_at     TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
    updated_at     TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
    CONSTRAINT check_report_status
        CHECK (current_status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI', 'IN_PROGRESS', 'RESOLVED', 'REOPENED'))
);

CREATE INDEX IF NOT EXISTS idx_reports_user_id        ON public.reports(user_id);
CREATE INDEX IF NOT EXISTS idx_reports_current_status ON public.reports(current_status);
CREATE INDEX IF NOT EXISTS idx_reports_severity_score ON public.reports(severity_score DESC);
CREATE INDEX IF NOT EXISTS idx_reports_created_at     ON public.reports(created_at DESC);

-- 6. IMAGES (Firebase Storage HTTPS URLs only — BEFORE = Citizen, AFTER = Completion Proof)
CREATE TABLE IF NOT EXISTS public.images (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    report_id   BIGINT      NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
    storage_url TEXT        NOT NULL,
    image_type  VARCHAR(20) NOT NULL CHECK (image_type IN ('BEFORE', 'AFTER')),
    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_images_report_id ON public.images(report_id);

-- 7. STATUS_HISTORY (Append-only audit log on every status transition)
CREATE TABLE IF NOT EXISTS public.status_history (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    report_id  BIGINT      NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
    changed_by UUID        REFERENCES public.users(id) ON DELETE SET NULL,
    status     VARCHAR(30) NOT NULL,
    note       TEXT,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_status_history_report_id ON public.status_history(report_id);

-- 8. ASSIGNMENTS (At most one active team assignment per report; note carries Operator instructions)
CREATE TABLE IF NOT EXISTS public.assignments (
    id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    report_id    BIGINT      NOT NULL UNIQUE REFERENCES public.reports(id) ON DELETE CASCADE,
    team_id      BIGINT      NOT NULL REFERENCES public.cleaning_teams(id) ON DELETE RESTRICT,
    assigned_by  UUID        REFERENCES public.users(id) ON DELETE SET NULL,
    note         TEXT,
    assigned_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    CONSTRAINT check_completed_after_assigned
        CHECK (completed_at IS NULL OR completed_at >= assigned_at)
);

CREATE INDEX IF NOT EXISTS idx_assignments_team_id ON public.assignments(team_id);

COMMIT;
