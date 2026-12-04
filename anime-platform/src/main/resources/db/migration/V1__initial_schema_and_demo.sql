-- ============================================================
-- AnimeDB · esquema inicial + datos demo
-- PostgreSQL 17
-- ============================================================

-- ============================================================
-- USUARIOS
-- ============================================================

CREATE TABLE account (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email VARCHAR(255) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  account_name VARCHAR(120),
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','SUSPENDED','DELETED')),
  email_verified_at TIMESTAMPTZ,
  last_login_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX uq_account_email_lower ON account (LOWER(email));

CREATE TABLE profile (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  account_id BIGINT NOT NULL REFERENCES account(id) ON DELETE CASCADE,
  name VARCHAR(80) NOT NULL,
  is_kids BOOLEAN NOT NULL DEFAULT FALSE,
  max_age INTEGER CHECK (max_age IS NULL OR max_age IN (0,7,13,16,18)),
  language VARCHAR(10) NOT NULL DEFAULT 'es',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX uq_profile_account_name_lower ON profile (account_id, LOWER(name));
CREATE INDEX idx_profile_account ON profile (account_id);

-- ============================================================
-- CATÁLOGO
-- ============================================================

CREATE TABLE media (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category VARCHAR(20) NOT NULL CHECK (category IN ('ANIME','CARTOON','LIVE_ACTION','OTHER')),
  media_format VARCHAR(20) NOT NULL CHECK (media_format IN ('SERIES','MOVIE','OVA','ONA','SPECIAL','SHORT')),
  demographic VARCHAR(20) CHECK (demographic IS NULL OR demographic IN ('SHOUNEN','SEINEN','SHOJO','JOSEI','KODOMO','NONE')),
  title VARCHAR(250) NOT NULL,
  original_title VARCHAR(250),
  slug VARCHAR(280) NOT NULL UNIQUE,
  synopsis TEXT,
  release_year INTEGER CHECK (release_year IS NULL OR release_year BETWEEN 1900 AND 2200),
  end_year INTEGER CHECK (end_year IS NULL OR end_year BETWEEN 1900 AND 2200),
  status VARCHAR(20) NOT NULL DEFAULT 'FINISHED' CHECK (status IN ('ONGOING','FINISHED','UPCOMING','CANCELLED')),
  min_age INTEGER NOT NULL DEFAULT 0 CHECK (min_age IN (0,7,13,16,18)),
  duration_minutes INTEGER CHECK (duration_minutes IS NULL OR duration_minutes > 0),
  episode_duration_minutes INTEGER CHECK (episode_duration_minutes IS NULL OR episode_duration_minutes > 0),
  country VARCHAR(80),
  studio VARCHAR(150),
  trailer_url TEXT,
  is_featured BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (end_year IS NULL OR release_year IS NULL OR end_year >= release_year)
);
CREATE INDEX idx_media_category ON media (category);
CREATE INDEX idx_media_format ON media (media_format);
CREATE INDEX idx_media_status ON media (status);
CREATE INDEX idx_media_release_year ON media (release_year);
CREATE INDEX idx_media_title_lower ON media (LOWER(title));
CREATE INDEX idx_media_featured ON media (is_featured) WHERE is_featured;

CREATE TABLE genre (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(100) NOT NULL UNIQUE,
  slug VARCHAR(120) NOT NULL UNIQUE,
  description TEXT
);

CREATE TABLE media_genre (
  media_id BIGINT NOT NULL REFERENCES media(id) ON DELETE CASCADE,
  genre_id BIGINT NOT NULL REFERENCES genre(id) ON DELETE CASCADE,
  PRIMARY KEY (media_id, genre_id)
);
CREATE INDEX idx_media_genre_genre ON media_genre (genre_id);

CREATE TABLE season (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  media_id BIGINT NOT NULL REFERENCES media(id) ON DELETE CASCADE,
  season_number INTEGER NOT NULL CHECK (season_number > 0),
  title VARCHAR(250),
  synopsis TEXT,
  release_year INTEGER CHECK (release_year IS NULL OR release_year BETWEEN 1900 AND 2200),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (media_id, season_number)
);

CREATE TABLE episode (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  season_id BIGINT NOT NULL REFERENCES season(id) ON DELETE CASCADE,
  episode_number INTEGER NOT NULL CHECK (episode_number > 0),
  title VARCHAR(250) NOT NULL,
  synopsis TEXT,
  duration_seconds INTEGER CHECK (duration_seconds IS NULL OR duration_seconds > 0),
  air_date DATE,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','INACTIVE','UPCOMING')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (season_id, episode_number)
);

-- ============================================================
-- IMÁGENES
-- ============================================================

CREATE TABLE image_asset (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  media_id BIGINT REFERENCES media(id) ON DELETE CASCADE,
  season_id BIGINT REFERENCES season(id) ON DELETE CASCADE,
  episode_id BIGINT REFERENCES episode(id) ON DELETE CASCADE,
  profile_id BIGINT REFERENCES profile(id) ON DELETE CASCADE,
  image_type VARCHAR(20) NOT NULL CHECK (image_type IN ('POSTER','BACKDROP','GALLERY','THUMBNAIL','AVATAR','LOGO')),
  image_data BYTEA NOT NULL,
  mime_type VARCHAR(100) NOT NULL CHECK (mime_type LIKE 'image/%'),
  width INTEGER CHECK (width IS NULL OR width > 0),
  height INTEGER CHECK (height IS NULL OR height > 0),
  alt_text VARCHAR(255),
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (num_nonnulls(media_id, season_id, episode_id, profile_id) = 1)
);
CREATE INDEX idx_image_asset_media ON image_asset (media_id, image_type, sort_order);
CREATE INDEX idx_image_asset_season ON image_asset (season_id, image_type, sort_order);
CREATE INDEX idx_image_asset_episode ON image_asset (episode_id, image_type, sort_order);
CREATE INDEX idx_image_asset_profile ON image_asset (profile_id, image_type, sort_order);

-- ============================================================
-- VÍDEOS Y SUBTÍTULOS
-- ============================================================

CREATE TABLE video_source (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  media_id BIGINT REFERENCES media(id) ON DELETE CASCADE,
  episode_id BIGINT REFERENCES episode(id) ON DELETE CASCADE,
  label VARCHAR(100),
  source_type VARCHAR(10) NOT NULL DEFAULT 'URL' CHECK (source_type IN ('URL','LOCAL')),
  url TEXT NOT NULL,
  mime_type VARCHAR(150),
  quality VARCHAR(20),
  audio_language VARCHAR(10),
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  size_bytes BIGINT CHECK (size_bytes IS NULL OR size_bytes >= 0),
  duration_seconds INTEGER CHECK (duration_seconds IS NULL OR duration_seconds > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (num_nonnulls(media_id, episode_id) = 1)
);
CREATE INDEX idx_video_source_media ON video_source (media_id);
CREATE INDEX idx_video_source_episode ON video_source (episode_id);
CREATE UNIQUE INDEX uq_video_source_primary_media
  ON video_source (media_id) WHERE is_primary AND media_id IS NOT NULL;
CREATE UNIQUE INDEX uq_video_source_primary_episode
  ON video_source (episode_id) WHERE is_primary AND episode_id IS NOT NULL;

CREATE TABLE subtitle (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  video_source_id BIGINT NOT NULL REFERENCES video_source(id) ON DELETE CASCADE,
  language_code VARCHAR(10) NOT NULL,
  label VARCHAR(100),
  subtitle_format VARCHAR(10) NOT NULL CHECK (subtitle_format IN ('SRT','VTT','ASS','SSA')),
  url TEXT NOT NULL,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (video_source_id, language_code, subtitle_format)
);
CREATE INDEX idx_subtitle_source ON subtitle (video_source_id);

-- ============================================================
-- LISTAS Y PROGRESO
-- ============================================================

CREATE TABLE profile_list (
  profile_id BIGINT NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
  media_id BIGINT NOT NULL REFERENCES media(id) ON DELETE CASCADE,
  list_type VARCHAR(20) NOT NULL CHECK (list_type IN ('FAVORITE','WATCHLIST')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (profile_id, media_id, list_type)
);
CREATE INDEX idx_profile_list_media ON profile_list (media_id);

CREATE TABLE profile_watch_progress (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  profile_id BIGINT NOT NULL REFERENCES profile(id) ON DELETE CASCADE,
  media_id BIGINT REFERENCES media(id) ON DELETE CASCADE,
  episode_id BIGINT REFERENCES episode(id) ON DELETE CASCADE,
  position_seconds INTEGER NOT NULL DEFAULT 0 CHECK (position_seconds >= 0),
  duration_seconds INTEGER CHECK (duration_seconds IS NULL OR duration_seconds > 0),
  completed BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (num_nonnulls(media_id, episode_id) = 1)
);
CREATE UNIQUE INDEX uq_progress_profile_media
  ON profile_watch_progress (profile_id, media_id) WHERE media_id IS NOT NULL;
CREATE UNIQUE INDEX uq_progress_profile_episode
  ON profile_watch_progress (profile_id, episode_id) WHERE episode_id IS NOT NULL;
CREATE INDEX idx_progress_profile_updated
  ON profile_watch_progress (profile_id, updated_at DESC);

-- ============================================================
-- DATOS DEMO · GÉNEROS
-- ============================================================

INSERT INTO genre (name, slug, description) VALUES
('Acción','accion','Combates y aventuras'),
('Aventura','aventura','Viajes y exploración'),
('Fantasía','fantasia','Mundos mágicos y poderes'),
('Comedia','comedia','Humor y situaciones divertidas'),
('Drama','drama','Historias emotivas'),
('Ciencia ficción','ciencia-ficcion','Tecnología y futuros'),
('Romance','romance','Relaciones sentimentales'),
('Misterio','misterio','Secretos e investigaciones'),
('Slice of Life','slice-of-life','Vida cotidiana'),
('Deportes','deportes','Competencias deportivas'),
('Terror','terror','Miedo y suspenso'),
('Thriller','thriller','Tensión y giros'),
('Mecha','mecha','Robots gigantes'),
('Isekai','isekai','Viajes a otros mundos'),
('Música','musica','Bandas e idols'),
('Sobrenatural','sobrenatural','Fenómenos paranormales'),
('Histórico','historico','Épocas pasadas'),
('Militar','militar','Guerras y estrategia');

-- ============================================================
-- DATOS DEMO · TÍTULOS
-- ============================================================

INSERT INTO media
(category, media_format, demographic, title, original_title, slug, synopsis,
 release_year, end_year, status, min_age, duration_minutes,
 episode_duration_minutes, country, studio, trailer_url, is_featured)
VALUES
('ANIME','SERIES','SHOUNEN','Crónicas del Viento','Kaze no Monogatari','cronicas-del-viento',
 'Una joven exploradora descubre un poder ligado a las antiguas corrientes del cielo y debe proteger su aldea de una tormenta que nunca termina.',
 2024,NULL,'ONGOING',13,NULL,24,'Japón','Estudio Aurora',NULL,TRUE),

('ANIME','SERIES','SHOUNEN','La Leyenda del Zorro','Kitsune no Densetsu','la-leyenda-del-zorro',
 'Un aprendiz de guardián protege un pueblo rodeado por un bosque encantado donde los espíritus no siempre son amistosos.',
 2023,2023,'FINISHED',7,NULL,24,'Japón','Estudio Roble',NULL,FALSE),

('ANIME','MOVIE','SEINEN','El Último Samurái','Saigo no Samurai','el-ultimo-samurai',
 'Un samurái retirado toma una última misión para proteger a una aldea de un señor de la guerra.',
 2022,2022,'FINISHED',16,118,NULL,'Japón','Estudio Kaze',NULL,TRUE),

('CARTOON','SERIES','NONE','Aventuras de la Selva','Jungle Adventures','aventuras-de-la-selva',
 'Un grupo de animales curiosos explora la selva y aprende a resolver problemas juntos.',
 2021,2023,'FINISHED',0,NULL,12,'Estados Unidos','Cartoon House',NULL,FALSE),

('LIVE_ACTION','SERIES','NONE','Sombras de la Ciudad','City Shadows','sombras-de-la-ciudad',
 'Una detective y un periodista investigan una red de secretos que conecta a las familias más poderosas de la ciudad.',
 2025,NULL,'ONGOING',16,NULL,45,'España','Nova Studios',NULL,FALSE);

INSERT INTO media_genre (media_id, genre_id)
SELECT m.id, g.id
FROM (VALUES
('cronicas-del-viento','aventura'),
('cronicas-del-viento','fantasia'),
('cronicas-del-viento','accion'),
('cronicas-del-viento','drama'),
('la-leyenda-del-zorro','aventura'),
('la-leyenda-del-zorro','fantasia'),
('la-leyenda-del-zorro','misterio'),
('la-leyenda-del-zorro','sobrenatural'),
('el-ultimo-samurai','accion'),
('el-ultimo-samurai','drama'),
('el-ultimo-samurai','historico'),
('aventuras-de-la-selva','aventura'),
('aventuras-de-la-selva','comedia'),
('aventuras-de-la-selva','slice-of-life'),
('sombras-de-la-ciudad','misterio'),
('sombras-de-la-ciudad','thriller'),
('sombras-de-la-ciudad','drama')
) AS x(media_slug, genre_slug)
JOIN media m ON m.slug = x.media_slug
JOIN genre g ON g.slug = x.genre_slug;

-- ============================================================
-- DATOS DEMO · TEMPORADAS
-- ============================================================

INSERT INTO season (media_id, season_number, title, synopsis, release_year)
SELECT id, 1, 'Temporada 1', 'El comienzo de la aventura.', 2024 FROM media WHERE slug='cronicas-del-viento'
UNION ALL
SELECT id, 2, 'Temporada 2', 'Nuevos territorios y desafíos.', 2025 FROM media WHERE slug='cronicas-del-viento'
UNION ALL
SELECT id, 1, 'Temporada 1', 'El misterio del bosque.', 2023 FROM media WHERE slug='la-leyenda-del-zorro'
UNION ALL
SELECT id, 1, 'Temporada 1', 'Aventuras en la selva.', 2021 FROM media WHERE slug='aventuras-de-la-selva'
UNION ALL
SELECT id, 1, 'Temporada 1', 'La ciudad nunca duerme.', 2025 FROM media WHERE slug='sombras-de-la-ciudad';

-- ============================================================
-- DATOS DEMO · EPISODIOS
-- ============================================================

INSERT INTO episode
(season_id, episode_number, title, synopsis, duration_seconds, air_date, status)
SELECT
  s.id,
  ep.n,
  CASE ep.n
    WHEN 1 THEN 'El comienzo'
    WHEN 2 THEN 'Una señal en el cielo'
    WHEN 3 THEN 'Un aliado inesperado'
    ELSE 'Episodio ' || LPAD(ep.n::text, 2, '0')
  END,
  'Episodio de demostración de ' || m.title || ' · ' || s.title,
  COALESCE(m.episode_duration_minutes, 24) * 60,
  make_date(COALESCE(s.release_year, m.release_year, 2024)::int, 1, 1) + ((ep.n - 1) * 7),
  CASE
    WHEN m.status = 'FINISHED' THEN 'ACTIVE'
    WHEN ep.n <= 5 THEN 'ACTIVE'
    ELSE 'UPCOMING'
  END
FROM season s
JOIN media m ON m.id = s.media_id
CROSS JOIN generate_series(1, 6) AS ep(n)
WHERE m.media_format = 'SERIES';

-- ============================================================
-- IMÁGENES PLACEHOLDER SVG
-- ============================================================

CREATE OR REPLACE FUNCTION animedb_placeholder_svg(
  p_title TEXT, p_subtitle TEXT, p_width INT, p_height INT,
  p_color1 TEXT, p_color2 TEXT
) RETURNS BYTEA LANGUAGE SQL AS $$
SELECT convert_to(
  '<svg xmlns="http://www.w3.org/2000/svg" width="' || p_width || '" height="' || p_height ||
  '" viewBox="0 0 ' || p_width || ' ' || p_height || '">' ||
  '<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">' ||
  '<stop offset="0" stop-color="' || p_color1 || '"/>' ||
  '<stop offset="1" stop-color="' || p_color2 || '"/></linearGradient></defs>' ||
  '<rect width="100%" height="100%" fill="url(#g)"/>' ||
  '<text x="50%" y="45%" font-family="Arial,sans-serif" font-size="' ||
  GREATEST(p_width / 12, 24) || '" fill="#fff" text-anchor="middle" font-weight="bold" ' ||
  'textLength="' || (p_width * 0.9)::int || '" lengthAdjust="spacingAndGlyphs">' ||
  p_title || '</text>' ||
  '<text x="50%" y="57%" font-family="Arial,sans-serif" font-size="' ||
  GREATEST(p_width / 30, 14) || '" fill="#e2e8f0" text-anchor="middle" ' ||
  'textLength="' || (p_width * 0.8)::int || '" lengthAdjust="spacingAndGlyphs">' ||
  p_subtitle || '</text></svg>',
  'UTF8'
);
$$;

INSERT INTO image_asset (media_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT m.id, 'POSTER',
  animedb_placeholder_svg(m.title, 'Póster', 400, 600, '#1e293b', '#7c3aed'),
  'image/svg+xml', 400, 600, m.title || ' · póster', 0
FROM media m;

INSERT INTO image_asset (media_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT m.id, 'BACKDROP',
  animedb_placeholder_svg(m.title, 'Fondo', 1600, 900, '#0f172a', '#0ea5e9'),
  'image/svg+xml', 1600, 900, m.title || ' · fondo', 0
FROM media m;

INSERT INTO image_asset (media_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT m.id, 'GALLERY',
  animedb_placeholder_svg(
    m.title, 'Escena ' || g.n, 1280, 720,
    CASE g.n WHEN 1 THEN '#1e1b4b' WHEN 2 THEN '#3b0764' ELSE '#164e63' END,
    CASE g.n WHEN 1 THEN '#9333ea' WHEN 2 THEN '#db2777' ELSE '#0891b2' END
  ),
  'image/svg+xml', 1280, 720, m.title || ' · escena ' || g.n, g.n
FROM media m
CROSS JOIN generate_series(1, 3) AS g(n);

INSERT INTO image_asset (season_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT s.id, 'POSTER',
  animedb_placeholder_svg(m.title || ' · T' || s.season_number, 'Temporada ' || s.season_number,
    400, 600, '#111827', '#b45309'),
  'image/svg+xml', 400, 600, m.title || ' · temporada ' || s.season_number, 0
FROM season s
JOIN media m ON m.id = s.media_id;

INSERT INTO image_asset (season_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT s.id, 'BACKDROP',
  animedb_placeholder_svg(m.title || ' · T' || s.season_number, 'Fondo temporada ' || s.season_number,
    1280, 720, '#0f172a', '#7c2d12'),
  'image/svg+xml', 1280, 720, m.title || ' · fondo temporada ' || s.season_number, 0
FROM season s
JOIN media m ON m.id = s.media_id;

INSERT INTO image_asset (episode_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT e.id, 'THUMBNAIL',
  animedb_placeholder_svg(m.title || ' · E' || e.episode_number, 'Episodio ' || e.episode_number,
    640, 360, '#0f172a', '#059669'),
  'image/svg+xml', 640, 360, m.title || ' · episodio ' || e.episode_number, 0
FROM episode e
JOIN season s ON s.id = e.season_id
JOIN media m ON m.id = s.media_id;

-- ============================================================
-- VÍDEOS LOCALES · SERIES
-- videos/anime/2024/cronicas-del-viento/temporada-01/s01e01.mp4
-- ============================================================

INSERT INTO video_source
(episode_id, label, source_type, url, mime_type, quality, audio_language, is_primary)
SELECT
  e.id,
  '1080p',
  'LOCAL',
  'videos/' ||
  LOWER(REPLACE(m.category, '_', '-')) || '/' ||
  COALESCE(m.release_year::text, 'sin-ano') || '/' ||
  m.slug || '/temporada-' || LPAD(s.season_number::text, 2, '0') || '/' ||
  's' || LPAD(s.season_number::text, 2, '0') ||
  'e' || LPAD(e.episode_number::text, 2, '0') || '.mp4',
  'video/mp4',
  '1080p',
  CASE m.category WHEN 'ANIME' THEN 'ja' WHEN 'CARTOON' THEN 'en' ELSE 'es' END,
  TRUE
FROM episode e
JOIN season s ON s.id = e.season_id
JOIN media m ON m.id = s.media_id
WHERE e.status = 'ACTIVE';

-- ============================================================
-- VÍDEOS LOCALES · PELÍCULAS / OVA / ONA / ESPECIALES
-- videos/anime/2022/el-ultimo-samurai/el-ultimo-samurai.mp4
-- ============================================================

INSERT INTO video_source
(media_id, label, source_type, url, mime_type, quality, audio_language, is_primary)
SELECT
  id,
  '1080p',
  'LOCAL',
  'videos/' ||
  LOWER(REPLACE(category, '_', '-')) || '/' ||
  COALESCE(release_year::text, 'sin-ano') || '/' ||
  slug || '/' || slug || '.mp4',
  'video/mp4',
  '1080p',
  CASE category WHEN 'ANIME' THEN 'ja' WHEN 'CARTOON' THEN 'en' ELSE 'es' END,
  TRUE
FROM media
WHERE media_format IN ('MOVIE','OVA','ONA','SPECIAL','SHORT');

-- ============================================================
-- SUBTÍTULOS LOCALES
-- s01e01.es.vtt junto al vídeo
-- ============================================================

INSERT INTO subtitle
(video_source_id, language_code, label, subtitle_format, url, is_default)
SELECT
  vs.id,
  'es',
  'Español',
  'VTT',
  regexp_replace(vs.url, '\.mp4$', '.es.vtt'),
  TRUE
FROM video_source vs;

-- ============================================================
-- CUENTA Y PERFILES DEMO
-- ============================================================

INSERT INTO account (email, password_hash, account_name)
VALUES (
  'demo@animedb.local',
  '$2a$10$dXJ3SW6G7P50lGmMkkmwe.20cQQubK3.HZWzG3YB1tlRy.fqvM/BG',
  'Cuenta Demo'
);

INSERT INTO profile (account_id, name, is_kids, max_age, language)
SELECT id, 'Alejandro', FALSE, NULL, 'es'
FROM account WHERE email = 'demo@animedb.local';

INSERT INTO profile (account_id, name, is_kids, max_age, language)
SELECT id, 'Pequeños', TRUE, 7, 'es'
FROM account WHERE email = 'demo@animedb.local';

INSERT INTO image_asset (profile_id, image_type, image_data, mime_type, width, height, alt_text, sort_order)
SELECT p.id, 'AVATAR',
  animedb_placeholder_svg(p.name, 'Perfil', 256, 256, '#0f172a', '#db2777'),
  'image/svg+xml', 256, 256, p.name || ' · avatar', 0
FROM profile p;

INSERT INTO profile_list (profile_id, media_id, list_type)
SELECT p.id, m.id, 'FAVORITE'
FROM profile p
JOIN account a ON a.id = p.account_id
JOIN media m ON m.slug IN ('cronicas-del-viento','el-ultimo-samurai')
WHERE a.email = 'demo@animedb.local' AND p.name = 'Alejandro';

INSERT INTO profile_list (profile_id, media_id, list_type)
SELECT p.id, m.id, 'WATCHLIST'
FROM profile p
JOIN account a ON a.id = p.account_id
JOIN media m ON m.slug IN ('la-leyenda-del-zorro','aventuras-de-la-selva')
WHERE a.email = 'demo@animedb.local' AND p.name = 'Alejandro';

INSERT INTO profile_list (profile_id, media_id, list_type)
SELECT p.id, m.id, 'FAVORITE'
FROM profile p
JOIN account a ON a.id = p.account_id
JOIN media m ON m.slug = 'aventuras-de-la-selva'
WHERE a.email = 'demo@animedb.local' AND p.name = 'Pequeños';

INSERT INTO profile_watch_progress
(profile_id, episode_id, position_seconds, duration_seconds, completed)
SELECT p.id, e.id, 300, m.episode_duration_minutes * 60, FALSE
FROM profile p
JOIN account a ON a.id = p.account_id
JOIN media m ON m.slug = 'cronicas-del-viento'
JOIN season s ON s.media_id = m.id AND s.season_number = 1
JOIN episode e ON e.season_id = s.id AND e.episode_number = 1
WHERE a.email = 'demo@animedb.local' AND p.name = 'Alejandro';

DROP FUNCTION IF EXISTS animedb_placeholder_svg(TEXT,TEXT,INT,INT,TEXT,TEXT);
