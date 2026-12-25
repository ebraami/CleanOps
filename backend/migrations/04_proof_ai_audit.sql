ALTER TABLE public.proofs
    ADD COLUMN IF NOT EXISTS ai_cleared boolean,
    ADD COLUMN IF NOT EXISTS ai_duplicate_suspect boolean,
    ADD COLUMN IF NOT EXISTS ai_after_score numeric(6,2),
    ADD COLUMN IF NOT EXISTS ai_audit_summary text,
    ADD COLUMN IF NOT EXISTS ai_blur_warning boolean;