-- ============================================================
-- AnimeDB · reset destructivo
-- PostgreSQL 17
--
-- Borra TODAS las tablas del catálogo antiguo y nuevo, incluida
-- la tabla de historial de Flyway. Después, al arrancar el
-- backend, Flyway aplicará V1__initial_schema_and_demo.sql.
--
-- Uso:
--   psql -U anime_user -d anime_db -f scripts/reset-database.sql
--
-- ¡Haz backup antes!
-- ============================================================

DROP FUNCTION IF EXISTS animedb_placeholder_svg(TEXT,TEXT,INT,INT,TEXT,TEXT);

DROP TABLE IF EXISTS profile_watch_progress CASCADE;
DROP TABLE IF EXISTS profile_list CASCADE;
DROP TABLE IF EXISTS subtitle CASCADE;
DROP TABLE IF EXISTS video_source CASCADE;
DROP TABLE IF EXISTS transcoding_job CASCADE;
DROP TABLE IF EXISTS media_image CASCADE;
DROP TABLE IF EXISTS media_file CASCADE;
DROP TABLE IF EXISTS image_asset CASCADE;
DROP TABLE IF EXISTS media_genre CASCADE;
DROP TABLE IF EXISTS episode CASCADE;
DROP TABLE IF EXISTS season CASCADE;
DROP TABLE IF EXISTS genre CASCADE;
DROP TABLE IF EXISTS media CASCADE;
DROP TABLE IF EXISTS profile CASCADE;
DROP TABLE IF EXISTS account CASCADE;
DROP TABLE IF EXISTS flyway_schema_history CASCADE;
