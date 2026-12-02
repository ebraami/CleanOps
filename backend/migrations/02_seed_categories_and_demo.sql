-- Idempotent demo data for 01_init_schema.sql
-- Demo credentials (change before sharing outside the project team):
-- operator.demo@cleanops.local / CleanOpsDemo2026!
-- team.demo@cleanops.local     / CleanOpsDemo2026!
-- pgcrypto generates a fresh BCrypt hash in PostgreSQL; plaintext is never stored.

INSERT INTO public.categories (name) VALUES
    ('Plastic'), ('Paper/Cardboard'), ('Glass'), ('Metal'), ('Organic/Trash')
ON CONFLICT (name) DO NOTHING;

INSERT INTO public.companies (name, service_area, invite_code, status)
VALUES ('CleanOps Demo Company', 'Central District', 'CLEAN2026', 'APPROVED')
ON CONFLICT (invite_code) DO NOTHING;

INSERT INTO public.cleaning_teams (company_id, name, area, active)
SELECT c.id, v.name, v.area, TRUE
FROM public.companies c
CROSS JOIN (VALUES ('Demo Team North', 'North District'),
                   ('Demo Team South', 'South District')) AS v(name, area)
WHERE c.invite_code = 'CLEAN2026'
  AND NOT EXISTS (
      SELECT 1 FROM public.cleaning_teams t
      WHERE t.company_id = c.id AND t.name = v.name
  );

INSERT INTO public.users (name, email, password_hash, role, account_status, company_id)
SELECT 'Demo Operator', 'operator.demo@cleanops.local',
       crypt('CleanOpsDemo2026!', gen_salt('bf', 12)),
       'OPERATOR', 'ACTIVE', c.id
FROM public.companies c
WHERE c.invite_code = 'CLEAN2026'
ON CONFLICT (email) DO NOTHING;

INSERT INTO public.users (name, email, password_hash, role, account_status, company_id, team_id)
SELECT 'Demo Team Member', 'team.demo@cleanops.local',
       crypt('CleanOpsDemo2026!', gen_salt('bf', 12)),
       'TEAM_MEMBER', 'ACTIVE', c.id, t.id
FROM public.companies c
JOIN public.cleaning_teams t ON t.company_id = c.id
WHERE c.invite_code = 'CLEAN2026'
  AND t.name = 'Demo Team North'
ON CONFLICT (email) DO NOTHING;
