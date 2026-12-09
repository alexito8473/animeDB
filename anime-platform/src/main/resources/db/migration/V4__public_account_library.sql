-- ============================================================
-- AnimeDB · biblioteca de usuarios públicos
-- ------------------------------------------------------------
-- Las tablas account, profile, profile_list y
-- profile_watch_progress ya existen desde V1. Esta migración
-- añade las valoraciones y el estado de temporadas vistas.
-- ============================================================

CREATE TABLE profile_media_rating (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  profile_id BIGINT NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
  media_id BIGINT NOT NULL REFERENCES media(id) ON DELETE CASCADE,
  rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (profile_id, media_id)
);
CREATE INDEX idx_profile_media_rating_profile
  ON profile_media_rating (profile_id, updated_at DESC);

CREATE TABLE profile_episode_rating (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  profile_id BIGINT NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
  episode_id BIGINT NOT NULL REFERENCES episode(id) ON DELETE CASCADE,
  rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (profile_id, episode_id)
);
CREATE INDEX idx_profile_episode_rating_profile
  ON profile_episode_rating (profile_id, updated_at DESC);
CREATE INDEX idx_profile_episode_rating_episode
  ON profile_episode_rating (episode_id);

CREATE TABLE profile_season_watch (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  profile_id BIGINT NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
  season_id BIGINT NOT NULL REFERENCES season(id) ON DELETE CASCADE,
  completed BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (profile_id, season_id)
);
CREATE INDEX idx_profile_season_watch_profile
  ON profile_season_watch (profile_id, updated_at DESC);

-- Acelera la lista de favoritos y el “continuar viendo” por perfil.
CREATE INDEX idx_profile_list_profile_type
  ON profile_list (profile_id, list_type, created_at DESC);
CREATE INDEX idx_progress_profile_episode
  ON profile_watch_progress (profile_id, episode_id)
  WHERE episode_id IS NOT NULL;
