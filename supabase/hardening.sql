-- Rhythm Pulse: leaderboard / cloud-save table hardening
-- Run in Supabase Dashboard -> SQL Editor (one query).
--
-- Goal: keep the public leaderboard working for the anonymous client while
-- removing the ability to grief other players' data and rejecting absurd rows.
-- Full ownership isolation (per-user saves) requires Supabase Auth and is a
-- separate, larger migration - see notes at the bottom.

-- ---------------------------------------------------------------------------
-- 1) Anonymous clients may only READ and INSERT - never update or delete.
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS "anon can delete invalid scores" ON public.scores;
DROP POLICY IF EXISTS "anon can delete" ON public.scores;
DROP POLICY IF EXISTS "anon can update" ON public.scores;
DROP POLICY IF EXISTS "Public can delete scores" ON public.scores;
DROP POLICY IF EXISTS "Public can update scores" ON public.scores;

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
-- 3) Show the resulting policies so the operator can confirm.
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
