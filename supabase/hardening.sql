-- Rhythm Pulse: leaderboard / cloud-save table hardening
-- Run in Supabase Dashboard -> SQL Editor (one query).
--
-- Verified on 2026-07-07: the public anon key can currently SELECT, INSERT,
-- UPDATE and DELETE rows in public.scores - any visitor can wipe the whole
-- leaderboard. This migration removes every policy and re-creates only the two
-- the game actually needs.

-- ---------------------------------------------------------------------------
-- 1) Remove EVERY existing policy on scores (whatever its name), then allow
--    anonymous clients only to read and insert.
-- ---------------------------------------------------------------------------
DO $$
DECLARE pol record;
BEGIN
  FOR pol IN
    SELECT policyname FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'scores'
  LOOP
    EXECUTE format('DROP POLICY %I ON public.scores', pol.policyname);
  END LOOP;
END $$;

ALTER TABLE public.scores ENABLE ROW LEVEL SECURITY;

CREATE POLICY "scores public read"   ON public.scores FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "scores public insert" ON public.scores FOR INSERT TO anon, authenticated WITH CHECK (true);

-- No UPDATE or DELETE policy: rows become append-only for the public.

-- ---------------------------------------------------------------------------
-- 2) Reject malformed/absurd rows at insert time (existing rows are not
--    re-validated thanks to NOT VALID).
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  ALTER TABLE public.scores DROP CONSTRAINT IF EXISTS scores_sane_values;
  ALTER TABLE public.scores ADD CONSTRAINT scores_sane_values CHECK (
    score >= 0 AND score <= 1000000
    AND char_length(player_name) BETWEEN 1 AND 20
    AND char_length(song_name) BETWEEN 1 AND 200
  ) NOT VALID;
  RAISE NOTICE 'scores_sane_values added';
EXCEPTION WHEN others THEN
  RAISE NOTICE 'Could not add score check (skipped): %', SQLERRM;
END $$;

-- ---------------------------------------------------------------------------
-- 3) Show the resulting policies so the operator can confirm (expect exactly
--    two rows: SELECT and INSERT).
-- ---------------------------------------------------------------------------
SELECT policyname, cmd, roles::text
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'scores'
ORDER BY cmd, policyname;

-- ---------------------------------------------------------------------------
-- Notes / next steps for full ownership (requires Supabase Auth):
--   1. Enable anonymous sign-ins: Authentication -> Providers -> Anonymous.
--   2. Client: supabase.auth.signInAnonymously() before any write, and use
--      auth.uid() as the owner instead of player_name.
--   3. Split cloud saves from scores: a cloud_saves table with RLS
--      (owner = auth.uid()) and per-user SELECT/INSERT/UPDATE/DELETE policies.
--   4. scores stays append-only for anon INSERT + SELECT (leaderboard).
-- ---------------------------------------------------------------------------
