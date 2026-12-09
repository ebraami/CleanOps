-- =============================================================================
-- CleanOps LLD Step 11 — Schema Parity, Invariant & Negative Constraint Tests
-- Run after 01_schema.sql and 02_seed.sql on PostgreSQL 15+
-- =============================================================================

-- 1. Verify exact 12 HLD tables exist in public schema
SELECT COUNT(*) AS table_count
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
  AND table_name IN (
    'users','applications','companies','teams','areas','locations',
    'categories','images','reports','assignments','proofs','tickets'
  );

-- 2. Verify seed integrity across core operational & soft-delete joins
SELECT r.id AS report_id, r.status, u.account_status AS citizen_status,
       a.name AS routed_area, t.name AS serving_team, p.review_status
FROM public.reports r
JOIN public.users u      ON u.id = r.citizen_id
JOIN public.locations l  ON l.id = r.location_id
JOIN public.areas a      ON a.id = l.area_id
JOIN public.teams t      ON t.id = a.team_id
LEFT JOIN public.proofs p ON p.report_id = r.id
ORDER BY r.created_at;

-- 3. Verify capacity usage query pattern (ACTIVE + PENDING_APPROVAL per Company)
SELECT c.name,
       c.max_ops_managers,
       COUNT(*) FILTER (WHERE u.role = 'OPERATIONS_MANAGER' AND u.account_status IN ('ACTIVE','PENDING_APPROVAL')) AS used_ops,
       c.max_team_members,
       COUNT(*) FILTER (WHERE u.role = 'TEAM_MEMBER'        AND u.account_status IN ('ACTIVE','PENDING_APPROVAL')) AS used_cleaners
FROM public.companies c
LEFT JOIN public.users u ON u.company_id = c.id
GROUP BY c.id;

-- 4. Verify dual-track Ticket routing query pattern
SELECT ticket_type, status, report_id IS NOT NULL AS linked_to_report
FROM public.tickets;

-- 5. Negative constraint tests (each DO block catches expected check/fk violations)
DO $$
BEGIN
    -- A) Ticket GENERAL_APP_FEEDBACK must NOT accept a report_id
    BEGIN
        INSERT INTO public.tickets (created_by, report_id, ticket_type, subject, description)
        VALUES ('20000000-0000-0000-0000-000000000002', '90000000-0000-0000-0000-000000000001', 'GENERAL_APP_FEEDBACK', 'Bad', 'Should fail');
        RAISE EXCEPTION 'Expected chk_tickets_type_report_binding failure!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'PASS A: chk_tickets_type_report_binding blocked illegal report_id';
    END;

    -- B) PENDING_AI Report must NOT store non-null severity_score
    BEGIN
        INSERT INTO public.locations (id, area_id, latitude, longitude) VALUES ('70000000-0000-0000-0000-000000000099', '60000000-0000-0000-0000-000000000001', 30.08, 31.32);
        INSERT INTO public.images    (id, photo_url) VALUES ('80000000-0000-0000-0000-000000000099', 'https://example.com/x.jpg');
        INSERT INTO public.reports   (citizen_id, location_id, image_id, status, severity_score)
        VALUES ('20000000-0000-0000-0000-000000000002', '70000000-0000-0000-0000-000000000099', '80000000-0000-0000-0000-000000000099', 'PENDING_AI', 5.0);
        RAISE EXCEPTION 'Expected chk_reports_pending_ai_nullable failure!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'PASS B: chk_reports_pending_ai_nullable blocked non-null AI score';
    END;

    -- C) Proof must NOT reference a mismatched Report different from Assignment.report_id
    BEGIN
        INSERT INTO public.proofs (assignment_id, report_id, submitted_by, photo_url)
        VALUES ('a0000000-0000-0000-0000-000000000001', '90000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000009', 'https://example.com/p.jpg');
        RAISE EXCEPTION 'Expected fk_proofs_assignment_report_match failure!';
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'PASS C: fk_proofs_assignment_report_match enforced report/assignment parity';
    END;

    -- Clean up temp test location/image if any rolled back inside subtransaction (PostgreSQL automatically rolled back subblock B)
END $$;
