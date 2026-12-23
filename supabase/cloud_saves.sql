-- Rhythm Pulse: cloud save + achievement tables (applied 2026-07-07)
-- These back the client's anonymous-auth flow:
--   * every browser signs in anonymously (supabase.auth.signInAnonymously)
--   * cloud saves are rows owned by auth.uid(), but publicly readable so a
--     save can be restored on another device by player name + password
--     (the payload is AES-GCM encrypted with the player's password)
--   * achievements are one row per user; readable by everyone for the
--     global unlock percentages

CREATE TABLE IF NOT EXISTS public.cloud_saves (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  player_name text,
  payload text NOT NULL,
  version int NOT NULL DEFAULT 1,
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.cloud_saves ENABLE ROW LEVEL SECURITY;
CREATE POLICY "cloud_saves owner write" ON public.cloud_saves
  FOR ALL TO authenticated
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "cloud_saves public read" ON public.cloud_saves
  FOR SELECT TO anon, authenticated USING (true);
GRANT SELECT ON public.cloud_saves TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.cloud_saves TO authenticated;

CREATE TABLE IF NOT EXISTS public.player_achievements (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  player_name text,
  unlocked jsonb NOT NULL DEFAULT '[]'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.player_achievements ENABLE ROW LEVEL SECURITY;
CREATE POLICY "player_achievements owner write" ON public.player_achievements
  FOR ALL TO authenticated
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "player_achievements public read" ON public.player_achievements
  FOR SELECT TO anon, authenticated USING (true);
GRANT SELECT ON public.player_achievements TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.player_achievements TO authenticated;
