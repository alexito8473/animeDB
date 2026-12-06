-- ============================================================
-- AnimeDB · miniatura de un episodio
--
-- Inserta o reemplaza la imagen THUMBNAIL de un episodio.
-- Genera este archivo con scripts/generate-episode-thumbnail.ps1
-- o sustituye <BASE64> por la imagen codificada en base64.
--
-- Uso:
--   psql -U anime_user -d anime_db -f scripts/episode-thumbnail.generated.sql
-- ============================================================

BEGIN;

-- 1) Eliminar la miniatura anterior del episodio
WITH objetivo AS (
  SELECT e.id AS episode_id
  FROM episode e
  JOIN season s ON s.id = e.season_id
  JOIN media  m ON m.id = s.media_id
  WHERE m.slug = 'frieren'       -- cambia el slug del medio
    AND s.season_number = 1      -- cambia la temporada
    AND e.episode_number = 1     -- cambia el episodio
)
DELETE FROM image_asset ia
USING objetivo o
WHERE ia.episode_id = o.episode_id
  AND ia.image_type = 'THUMBNAIL';

-- 2) Insertar la nueva miniatura
WITH objetivo AS (
  SELECT e.id AS episode_id
  FROM episode e
  JOIN season s ON s.id = e.season_id
  JOIN media  m ON m.id = s.media_id
  WHERE m.slug = 'frieren'
    AND s.season_number = 1
    AND e.episode_number = 1
)
INSERT INTO image_asset (
  episode_id,
  image_type,
  image_data,
  mime_type,
  width,
  height,
  alt_text,
  sort_order
)
SELECT
  episode_id,
  'THUMBNAIL',
  decode('<BASE64>', 'base64'),
  'image/jpeg',                  -- cambia a image/png si corresponde
  NULL,                          -- opcional: ancho real en píxeles
  NULL,                          -- opcional: alto real en píxeles
  'Miniatura T1E1',
  0
FROM objetivo;

COMMIT;
