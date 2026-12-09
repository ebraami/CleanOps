-- =============================================================================
-- CleanOps LLD Step 11 — Realistic Seed & Integration Scenario Data
-- Demonstrates: All 5 Roles (incl. Soft-Deleted Citizen), Pending + Approved Companies,
-- Staff Capacity (ACTIVE + PENDING_APPROVAL), Paired Areas/Teams, Zero-Loss Reports
-- (RESOLVED, PENDING_AI, Cancelled-then-Re-Routed), Proof, and Dual-Track Tickets.
-- Note: Demo password_hash uses standard BCrypt ($2a$10$) placeholder for 'CleanOps123!'
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. WASTE CATEGORIES (Aligned with YOLOv8 Trained Classes)
-- -----------------------------------------------------------------------------
INSERT INTO public.categories (id, name, description, active) VALUES
    ('10000000-0000-0000-0000-000000000001', 'Plastic',         'Plastic bottles, bags, containers, and packaging waste', TRUE),
    ('10000000-0000-0000-0000-000000000002', 'Paper/Cardboard', 'Cardboard boxes, paper packaging, and dry paper litter', TRUE),
    ('10000000-0000-0000-0000-000000000003', 'Glass',           'Broken or intact glass bottles and jars', TRUE),
    ('10000000-0000-0000-0000-000000000004', 'Metal',           'Aluminum cans, scrap metal, and tins', TRUE),
    ('10000000-0000-0000-0000-000000000005', 'Organic/Trash',   'Organic food waste, mixed street trash, and general debris', TRUE)
ON CONFLICT (name) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 2. USERS (Platform Admin, Active Citizens, Soft-Deleted Citizen, CM Applicants)
-- -----------------------------------------------------------------------------
INSERT INTO public.users (id, full_name, email, password_hash, auth_provider, google_id, phone, role, account_status, approved_at) VALUES
    -- R1: Platform Admin (Flutter Web Dashboard)
    ('20000000-0000-0000-0000-000000000001', 'Platform Admin', 'admin@cleanops.io',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', NULL, '+201000000001', 'PLATFORM_ADMIN', 'ACTIVE', '2026-12-01T08:00:00Z'),
    -- R2: Citizens (Email/Password + Google OAuth + Soft-Deleted anonymized Citizen)
    ('20000000-0000-0000-0000-000000000002', 'Nourhan Adel', 'nourhan.citizen@cleanops.io',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', NULL, '+201000000002', 'CITIZEN', 'ACTIVE', NULL),
    ('20000000-0000-0000-0000-000000000003', 'Karim Youssef', 'karim.google@cleanops.io',
     NULL, 'GOOGLE', 'google-oauth-sub-99881122', NULL, 'CITIZEN', 'ACTIVE', NULL),
    ('20000000-0000-0000-0000-000000000004', 'Deleted User', 'deleted_20000000-0000-0000-0000-000000000004@anonymized.local',
     NULL, 'LOCAL', NULL, NULL, 'CITIZEN', 'DELETED', NULL),
    -- R3: Company Managers (1 Approved Active CM + 1 Pending Application CM)
    ('20000000-0000-0000-0000-000000000005', 'Tarek Mansour', 'tarek@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', NULL, '+201000000005', 'COMPANY_MANAGER', 'ACTIVE', '2026-12-02T10:00:00Z'),
    ('20000000-0000-0000-0000-000000000006', 'Salma Hany', 'salma@ecodelta.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', NULL, '+201000000006', 'COMPANY_MANAGER', 'PENDING_APPROVAL', NULL)
ON CONFLICT (id) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 3. APPLICATIONS (1 Approved -> Company, 1 Pending with Withdraw option)
-- -----------------------------------------------------------------------------
INSERT INTO public.applications (
    id, applicant_user_id, reviewed_by, company_name, region_name, headquarters_address,
    description, registration_no, contact_email, contact_phone,
    max_ops_managers, max_team_members, status, rejection_reason, submitted_at, reviewed_at
) VALUES
    ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000005', '20000000-0000-0000-0000-000000000001',
     'GreenCairo Waste Services', 'Cairo Governorate', '18 El-Thawra St, Heliopolis, Cairo',
     'Urban municipal waste response across East & North Cairo zones.', 'CR-2026-88412', 'ops@greencairo.com', '+20224100001',
     5, 25, 'APPROVED', NULL, '2026-12-01T14:00:00Z', '2026-12-02T10:00:00Z'),
    ('30000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000006', NULL,
     'EcoDelta Urban Care', 'Giza Governorate', '44 Haram St, Giza',
     'Pending registration for Giza municipal waste cleanup zones.', 'CR-2026-99104', 'hello@ecodelta.com', '+20233800002',
     3, 15, 'PENDING', NULL, '2026-12-08T11:30:00Z', NULL)
ON CONFLICT (id) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 4. COMPANIES (Created Atomically From Approved Application)
-- -----------------------------------------------------------------------------
INSERT INTO public.companies (
    id, application_id, manager_user_id, name, region_name, headquarters_address,
    description, registration_no, contact_email, contact_phone, invite_code,
    max_ops_managers, max_team_members, active, created_at
) VALUES
    ('40000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000005',
     'GreenCairo Waste Services', 'Cairo Governorate', '18 El-Thawra St, Heliopolis, Cairo',
     'Urban municipal waste response across East & North Cairo zones.', 'CR-2026-88412', 'ops@greencairo.com', '+20224100001',
     'GC-2026-CAIRO', 5, 25, TRUE, '2026-12-02T10:00:00Z')
ON CONFLICT (id) DO NOTHING;

-- Link Approved Company Manager to Company
UPDATE public.users
SET company_id = '40000000-0000-0000-0000-000000000001'
WHERE id = '20000000-0000-0000-0000-000000000005';

-- -----------------------------------------------------------------------------
-- 5. OPERATIONS MANAGERS & TEAM MEMBERS (2 Ops Mgrs, 3 Active + 1 Pending Cleaner)
-- -----------------------------------------------------------------------------
INSERT INTO public.users (id, full_name, email, password_hash, auth_provider, phone, role, account_status, approved_at, company_id) VALUES
    -- Ops Managers (team_id stays NULL per chk_users_team_member_only; they lead via teams.ops_manager_id)
    ('20000000-0000-0000-0000-000000000007', 'Omar Sherif', 'omar.ops@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', '+201000000007', 'OPERATIONS_MANAGER', 'ACTIVE', '2026-12-02T12:00:00Z', '40000000-0000-0000-0000-000000000001'),
    ('20000000-0000-0000-0000-000000000008', 'Heba Nabil', 'heba.ops@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', '+201000000008', 'OPERATIONS_MANAGER', 'ACTIVE', '2026-12-02T12:15:00Z', '40000000-0000-0000-0000-000000000001'),
    -- Team Members (3 ACTIVE + 1 PENDING_APPROVAL occupying capacity slot)
    ('20000000-0000-0000-0000-000000000009', 'Mahmoud Ali', 'mahmoud.tm@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', '+201000000009', 'TEAM_MEMBER', 'ACTIVE', '2026-12-02T13:00:00Z', '40000000-0000-0000-0000-000000000001'),
    ('20000000-0000-0000-0000-000000000010', 'Mostafa Samir', 'mostafa.tm@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', '+201000000010', 'TEAM_MEMBER', 'ACTIVE', '2026-12-02T13:05:00Z', '40000000-0000-0000-0000-000000000001'),
    ('20000000-0000-0000-0000-000000000011', 'Ramy Reda', 'ramy.tm@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', '+201000000011', 'TEAM_MEMBER', 'ACTIVE', '2026-12-02T13:10:00Z', '40000000-0000-0000-0000-000000000001'),
    ('20000000-0000-0000-0000-000000000012', 'Ziad Ashraf', 'ziad.pending@greencairo.com',
     '$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5R4M1pY8W1G8p2r1T1x8G0c5G8w6e', 'LOCAL', '+201000000012', 'TEAM_MEMBER', 'PENDING_APPROVAL', NULL, '40000000-0000-0000-0000-000000000001')
ON CONFLICT (id) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 6. TEAMS & AREAS (2 Paired Operational Zones for Primary + 2nd-Optimal Re-Routing)
-- -----------------------------------------------------------------------------
INSERT INTO public.teams (id, company_id, ops_manager_id, name, max_members, active, created_at) VALUES
    ('50000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000007', 'Heliopolis Alpha Team', 10, TRUE, '2026-12-02T14:00:00Z'),
    ('50000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000008', 'Nasr City Bravo Team',  10, TRUE, '2026-12-02T14:05:00Z')
ON CONFLICT (id) DO NOTHING;

-- Assign active Team Members to Teams (>= 1 cleaner per active team)
UPDATE public.users SET team_id = '50000000-0000-0000-0000-000000000001' WHERE id IN ('20000000-0000-0000-0000-000000000009', '20000000-0000-0000-0000-000000000010');
UPDATE public.users SET team_id = '50000000-0000-0000-0000-000000000002' WHERE id = '20000000-0000-0000-0000-000000000011';

INSERT INTO public.areas (id, company_id, team_id, name, zone_code, center_latitude, center_longitude, coverage_radius_km, description, active) VALUES
    ('60000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001', '50000000-0000-0000-0000-000000000001',
     'Heliopolis District', 'CAI-HEL', 30.0910, 31.3220, 6.500, 'Covers Korba, Almaza, and El-Thawra corridor', TRUE),
    ('60000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001', '50000000-0000-0000-0000-000000000002',
     'Nasr City District', 'CAI-NSR', 30.0561, 31.3301, 7.000, 'Covers Abbas El-Akkad and Makram Ebeid corridor', TRUE)
ON CONFLICT (id) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 7. LOCATIONS, BEFORE IMAGES & REPORTS (3 Representative Lifecycle Cases)
-- -----------------------------------------------------------------------------
INSERT INTO public.locations (id, area_id, latitude, longitude, address_text) VALUES
    -- Report 1: Resolved in Heliopolis
    ('70000000-0000-0000-0000-000000000001', '60000000-0000-0000-0000-000000000001', 30.0895, 31.3248, 'Baghdad St, Korba, Heliopolis'),
    -- Report 2: PENDING_AI created by soft-deleted Citizen (Zero-Loss Proof)
    ('70000000-0000-0000-0000-000000000002', '60000000-0000-0000-0000-000000000001', 30.0940, 31.3290, 'Merghany St, Heliopolis'),
    -- Report 3: Overlapping spot initially in Heliopolis, cancelled & re-routed to 2nd optimal Nasr City Team
    ('70000000-0000-0000-0000-000000000003', '60000000-0000-0000-0000-000000000002', 30.0720, 31.3270, 'El-Tayaran Boundary St, Nasr City')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.images (id, photo_url, uploaded_at) VALUES
    ('80000000-0000-0000-0000-000000000001', 'https://firebasestorage.googleapis.com/v0/b/cleanops.appspot.com/o/reports%2Fbefore_1.jpg', '2026-12-05T09:00:00Z'),
    ('80000000-0000-0000-0000-000000000002', 'https://firebasestorage.googleapis.com/v0/b/cleanops.appspot.com/o/reports%2Fbefore_2.jpg', '2026-12-06T11:20:00Z'),
    ('80000000-0000-0000-0000-000000000003', 'https://firebasestorage.googleapis.com/v0/b/cleanops.appspot.com/o/reports%2Fbefore_3.jpg', '2026-12-07T14:10:00Z')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.reports (
    id, citizen_id, location_id, image_id, category_id, description,
    status, severity_score, severity_level, priority, created_at, resolved_at
) VALUES
    -- Resolved end-to-end report
    ('90000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', '70000000-0000-0000-0000-000000000001', '80000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001',
     'Overflowing plastic waste pile blocking sidewalk', 'RESOLVED', 8.40, 'HIGH', 'HIGH', '2026-12-05T09:00:05Z', '2026-12-05T14:30:00Z'),
    -- AI fallback report preserved from soft-deleted Citizen
    ('90000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000004', '70000000-0000-0000-0000-000000000002', '80000000-0000-0000-0000-000000000002', NULL,
     'Mixed debris behind apartment complex', 'PENDING_AI', NULL, NULL, NULL, '2026-12-06T11:20:05Z', NULL),
    -- Re-routed report (Team 1 assignment was CANCELLED; location_id now points to Area 2 / Team 2)
    ('90000000-0000-0000-0000-000000000003', '20000000-0000-0000-0000-000000000003', '70000000-0000-0000-0000-000000000003', '80000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000003',
     'Shattered glass near school crosswalk', 'ANALYZED', 9.10, 'CRITICAL', 'URGENT', '2026-12-07T14:10:04Z', NULL)
ON CONFLICT (id) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 8. ASSIGNMENTS & PROOFS (Completed Cleanup + Cancelled Re-Routed Assignment)
-- -----------------------------------------------------------------------------
INSERT INTO public.assignments (
    id, report_id, team_id, ops_manager_id, status, instructions, assigned_at, started_at, completed_at
) VALUES
    ('a0000000-0000-0000-0000-000000000001', '90000000-0000-0000-0000-000000000001', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000007',
     'COMPLETED', 'Prioritize morning collection and sweep sidewalk', '2026-12-05T10:00:00Z', '2026-12-05T11:00:00Z', '2026-12-05T14:30:00Z'),
    ('a0000000-0000-0000-0000-000000000002', '90000000-0000-0000-0000-000000000003', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000007',
     'CANCELLED', 'Cancelled due to truck maintenance; report reverted and re-routed to Nasr City Bravo Team', '2026-12-07T14:30:00Z', NULL, NULL)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.proofs (
    id, assignment_id, report_id, submitted_by, reviewed_by, photo_url,
    completion_notes, review_status, review_notes, submitted_at, reviewed_at
) VALUES
    ('b0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', '90000000-0000-0000-0000-000000000001',
     '20000000-0000-0000-0000-000000000009', '20000000-0000-0000-0000-000000000007',
     'https://firebasestorage.googleapis.com/v0/b/cleanops.appspot.com/o/proofs%2Fafter_1.jpg',
     'Cleared all plastic bags and washed curb.', 'APPROVED', 'Verified clean site.', '2026-12-05T13:50:00Z', '2026-12-05T14:30:00Z')
ON CONFLICT (id) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 9. DUAL-TRACK TICKETS (1 Company REPORT_ISSUE + 1 Admin GENERAL_APP_FEEDBACK)
-- -----------------------------------------------------------------------------
INSERT INTO public.tickets (
    id, created_by, report_id, reviewed_by, ticket_type, subject, description, status, resolution_note, created_at, resolved_at
) VALUES
    ('c0000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000009', '90000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000007',
     'REPORT_ISSUE', 'Blocked alley required extra container', 'Needed additional crew gear; escalated for Company Manager equipment allocation.',
     'ESCALATED', NULL, '2026-12-05T12:15:00Z', NULL),
    ('c0000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000003', NULL, '20000000-0000-0000-0000-000000000001',
     'GENERAL_APP_FEEDBACK', 'Dark mode & map pin lag on Android', 'Suggest adding high-contrast map pin feedback in Flutter Mobile App.',
     'IN_REVIEW', NULL, '2026-12-08T09:45:00Z', NULL)
ON CONFLICT (id) DO NOTHING;

COMMIT;
