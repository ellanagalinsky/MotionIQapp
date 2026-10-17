-- ============================================================
-- USER INJURIES TABLE + FIXED CATALOG VIEWS
-- Stores each user's active injuries with optional catalog link.
-- Views join here instead of the "Injuries" reference table.
-- ============================================================

CREATE TABLE IF NOT EXISTS user_injuries (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid REFERENCES auth.users NOT NULL,
  catalog_id      text REFERENCES injury_catalog(catalog_id),
  body_part       text NOT NULL,       -- BodyPart.rawValue from Swift
  severity        text NOT NULL        -- "mild" | "moderate" | "severe"
    CHECK (severity IN ('mild','moderate','severe')),
  side            text NOT NULL DEFAULT 'center'
    CHECK (side IN ('left','right','center','bilateral')),
  name            text,                -- display name (from catalog or user-entered)
  notes           text,
  pain_score      int CHECK (pain_score BETWEEN 0 AND 10),
  is_active       boolean NOT NULL DEFAULT true,
  date_reported   timestamptz NOT NULL DEFAULT now(),
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);

-- Index for the common per-user fetch
CREATE INDEX IF NOT EXISTS idx_user_injuries_user_id  ON user_injuries(user_id);
CREATE INDEX IF NOT EXISTS idx_user_injuries_catalog  ON user_injuries(catalog_id);
CREATE INDEX IF NOT EXISTS idx_user_injuries_active   ON user_injuries(user_id, is_active);

-- Auto-update updated_at on every row change
CREATE OR REPLACE FUNCTION update_user_injuries_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_user_injuries_updated_at ON user_injuries;
CREATE TRIGGER trg_user_injuries_updated_at
  BEFORE UPDATE ON user_injuries
  FOR EACH ROW EXECUTE FUNCTION update_user_injuries_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY
-- Users can only read and write their own rows.
-- ============================================================

ALTER TABLE user_injuries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users manage own injuries" ON user_injuries;
CREATE POLICY "Users manage own injuries"
  ON user_injuries
  FOR ALL
  USING  (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);


-- ============================================================
-- FIXED VIEWS — join against user_injuries, not "Injuries"
-- ============================================================

-- Blocked movement patterns per active user injury
CREATE OR REPLACE VIEW user_exercise_blocks AS
SELECT
  ui.id              AS injury_id,
  ui.user_id,
  ui.body_part,
  ui.catalog_id,
  ic.display_name    AS injury_name,
  ic.default_severity AS severity,
  unnest(ic.blocked_movement_patterns) AS blocked_pattern
FROM user_injuries ui
JOIN injury_catalog ic ON ui.catalog_id = ic.catalog_id
WHERE ui.is_active = true;

-- Safe movement patterns per active user injury
CREATE OR REPLACE VIEW user_safe_patterns AS
SELECT
  ui.id              AS injury_id,
  ui.user_id,
  ui.catalog_id,
  ic.display_name    AS injury_name,
  unnest(ic.safe_movement_patterns) AS safe_pattern
FROM user_injuries ui
JOIN injury_catalog ic ON ui.catalog_id = ic.catalog_id
WHERE ui.is_active = true;

-- Red-flag injuries requiring physician clearance
CREATE OR REPLACE VIEW user_red_flags AS
SELECT
  ui.id              AS injury_id,
  ui.user_id,
  ui.body_part,
  ic.display_name,
  ic.red_flags,
  ic.requires_physician
FROM user_injuries ui
JOIN injury_catalog ic ON ui.catalog_id = ic.catalog_id
WHERE ui.is_active = true
  AND ic.requires_physician = true;


-- ============================================================
-- VERIFY
-- ============================================================
SELECT
  table_name,
  column_name,
  data_type
FROM information_schema.columns
WHERE table_name = 'user_injuries'
ORDER BY ordinal_position;
