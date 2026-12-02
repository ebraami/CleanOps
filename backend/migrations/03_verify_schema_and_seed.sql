-- Run after 01_init_schema.sql and 02_seed_categories_and_demo.sql.
-- psql -d cleanops_db -v ON_ERROR_STOP=1 -f backend/migrations/03_verify_schema_and_seed.sql

DO $$
DECLARE
    table_count integer;
    category_count integer;
    company_count integer;
    team_count integer;
    staff_count integer;
    bcrypt_count integer;
BEGIN
    SELECT count(*) INTO table_count
    FROM information_schema.tables
    WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
      AND table_name IN ('companies','cleaning_teams','users','categories',
                         'reports','images','status_history','assignments');
    SELECT count(*) INTO category_count FROM public.categories
    WHERE name IN ('Plastic','Paper/Cardboard','Glass','Metal','Organic/Trash');
    SELECT count(*) INTO company_count FROM public.companies
    WHERE invite_code = 'CLEAN2026' AND status = 'APPROVED';
    SELECT count(*) INTO team_count FROM public.cleaning_teams t
    JOIN public.companies c ON c.id = t.company_id
    WHERE c.invite_code = 'CLEAN2026' AND t.name IN ('Demo Team North','Demo Team South');
    SELECT count(*) INTO staff_count FROM public.users
    WHERE email IN ('operator.demo@cleanops.local','team.demo@cleanops.local')
      AND account_status = 'ACTIVE'
      AND ((email = 'operator.demo@cleanops.local' AND role = 'OPERATOR')
        OR (email = 'team.demo@cleanops.local' AND role = 'TEAM_MEMBER'));
    SELECT count(*) INTO bcrypt_count FROM public.users
    WHERE email IN ('operator.demo@cleanops.local','team.demo@cleanops.local')
      AND left(password_hash, 4) IN ('$2a$','$2b$','$2y$');

    IF table_count <> 8 OR category_count <> 5 OR company_count <> 1
       OR team_count <> 2 OR staff_count <> 2 OR bcrypt_count <> 2 THEN
        RAISE EXCEPTION 'Verification failed: tables %, categories %, approved company %, teams %, active demo staff %, BCrypt hashes %',
            table_count, category_count, company_count, team_count, staff_count, bcrypt_count;
    END IF;
END $$;

SELECT 'tables' AS check_name, count(*) AS actual, 8 AS expected
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
  AND table_name IN ('companies','cleaning_teams','users','categories','reports','images','status_history','assignments')
UNION ALL
SELECT 'seeded_categories', count(*), 5 FROM public.categories
WHERE name IN ('Plastic','Paper/Cardboard','Glass','Metal','Organic/Trash')
UNION ALL
SELECT 'approved_CLEAN2026_company', count(*), 1 FROM public.companies
WHERE invite_code = 'CLEAN2026' AND status = 'APPROVED'
UNION ALL
SELECT 'CLEAN2026_teams', count(*), 2 FROM public.cleaning_teams t
JOIN public.companies c ON c.id = t.company_id
WHERE c.invite_code = 'CLEAN2026' AND t.name IN ('Demo Team North','Demo Team South')
UNION ALL
SELECT 'active_demo_staff_with_BCrypt', count(*), 2 FROM public.users
WHERE email IN ('operator.demo@cleanops.local','team.demo@cleanops.local')
  AND account_status = 'ACTIVE'
  AND left(password_hash, 4) IN ('$2a$','$2b$','$2y$');

SELECT name, email, role, account_status,
       company_id, team_id,
       left(password_hash, 4) IN ('$2a$','$2b$','$2y$') AS bcrypt_hash_present
FROM public.users
WHERE email IN ('operator.demo@cleanops.local','team.demo@cleanops.local')
ORDER BY role;
