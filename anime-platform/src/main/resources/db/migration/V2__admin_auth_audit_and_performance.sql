-- ============================================================
-- AnimeDB · autenticación de administradores, auditoría,
-- cola de correo y mejoras de rendimiento
-- PostgreSQL 17
-- ============================================================

-- Búsquedas por texto con trigramas. El LIKE '%texto%' de la API
-- puede aprovechar estos índices GIN.
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- ============================================================
-- ROLES Y PERMISOS
-- ============================================================

CREATE TABLE admin_role (
  code VARCHAR(40) PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  level INTEGER NOT NULL UNIQUE,
  description TEXT
);

CREATE TABLE admin_permission (
  code VARCHAR(60) PRIMARY KEY,
  description VARCHAR(255)
);

CREATE TABLE admin_role_permission (
  role_code VARCHAR(40) NOT NULL REFERENCES admin_role(code) ON DELETE CASCADE,
  permission_code VARCHAR(60) NOT NULL REFERENCES admin_permission(code) ON DELETE CASCADE,
  PRIMARY KEY (role_code, permission_code)
);

INSERT INTO admin_role (code, name, level, description) VALUES
  ('SUPER_ADMIN',    'Superadministrador', 100, 'Control total. Único y no eliminable.'),
  ('ADMIN_PRIMARY',  'Administrador principal', 80, 'Gestiona administradores y todo el contenido.'),
  ('ADMIN',          'Administrador', 60, 'Gestiona todo el contenido, sin administradores.'),
  ('EDITOR',         'Editor', 40, 'Crea y edita contenido, sin borrar.'),
  ('WRITER',         'Redactor', 30, 'Crea contenido.'),
  ('DELETER',        'Borrador', 20, 'Elimina contenido.'),
  ('READER',         'Lector', 10, 'Solo lectura del panel.');

INSERT INTO admin_permission (code, description) VALUES
  ('CONTENT_READ',   'Consultar medios, temporadas, episodios, géneros e imágenes.'),
  ('CONTENT_CREATE', 'Crear medios, temporadas, episodios, géneros y fuentes de vídeo.'),
  ('CONTENT_UPDATE', 'Editar medios, temporadas, episodios, géneros y fuentes de vídeo.'),
  ('CONTENT_DELETE', 'Eliminar medios, temporadas, episodios, géneros y fuentes de vídeo.'),
  ('STORAGE_READ',   'Consultar el almacenamiento de medios.'),
  ('STORAGE_WRITE',  'Subir archivos y crear carpetas.'),
  ('STORAGE_DELETE', 'Eliminar archivos y carpetas.'),
  ('ADMIN_MANAGE',   'Crear, editar y desactivar administradores.'),
  ('AUDIT_READ',     'Consultar la auditoría del panel.');

-- El superadministrador y el administrador principal tienen todos los permisos.
INSERT INTO admin_role_permission (role_code, permission_code)
SELECT 'SUPER_ADMIN', code FROM admin_permission;

INSERT INTO admin_role_permission (role_code, permission_code)
SELECT 'ADMIN_PRIMARY', code FROM admin_permission;

INSERT INTO admin_role_permission (role_code, permission_code) VALUES
  ('ADMIN',   'CONTENT_READ'),
  ('ADMIN',   'CONTENT_CREATE'),
  ('ADMIN',   'CONTENT_UPDATE'),
  ('ADMIN',   'CONTENT_DELETE'),
  ('ADMIN',   'STORAGE_READ'),
  ('ADMIN',   'STORAGE_WRITE'),
  ('ADMIN',   'STORAGE_DELETE'),

  ('EDITOR',  'CONTENT_READ'),
  ('EDITOR',  'CONTENT_CREATE'),
  ('EDITOR',  'CONTENT_UPDATE'),
  ('EDITOR',  'STORAGE_READ'),
  ('EDITOR',  'STORAGE_WRITE'),

  ('WRITER',  'CONTENT_READ'),
  ('WRITER',  'CONTENT_CREATE'),
  ('WRITER',  'STORAGE_READ'),
  ('WRITER',  'STORAGE_WRITE'),

  ('DELETER', 'CONTENT_READ'),
  ('DELETER', 'CONTENT_DELETE'),
  ('DELETER', 'STORAGE_READ'),
  ('DELETER', 'STORAGE_DELETE'),

  ('READER',  'CONTENT_READ'),
  ('READER',  'STORAGE_READ');

-- ============================================================
-- ADMINISTRADORES
-- ============================================================

CREATE TABLE admin_user (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username VARCHAR(60) NOT NULL,
  email VARCHAR(255) NOT NULL,
  display_name VARCHAR(120),
  password_hash VARCHAR(255) NOT NULL,
  role_code VARCHAR(40) NOT NULL REFERENCES admin_role(code),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  must_change_password BOOLEAN NOT NULL DEFAULT FALSE,
  failed_login_attempts INTEGER NOT NULL DEFAULT 0,
  locked_until TIMESTAMPTZ,
  last_login_at TIMESTAMPTZ,
  password_changed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX uq_admin_user_username_lower ON admin_user (LOWER(username));
CREATE UNIQUE INDEX uq_admin_user_email_lower ON admin_user (LOWER(email));
CREATE INDEX idx_admin_user_role ON admin_user (role_code);
CREATE INDEX idx_admin_user_active ON admin_user (active);

-- Garantiza a nivel de base de datos que solo exista un superadministrador
-- activo y un único administrador principal activo, incluso con peticiones
-- simultáneas. La V3 endurece el índice del superadministrador.
CREATE UNIQUE INDEX uq_admin_single_super_admin
  ON admin_user (role_code)
  WHERE role_code = 'SUPER_ADMIN' AND active;

CREATE UNIQUE INDEX uq_admin_single_primary
  ON admin_user (role_code)
  WHERE role_code = 'ADMIN_PRIMARY' AND active;

-- ============================================================
-- TOKENS DE RESTABLECIMIENTO Y SOLICITUDES
-- ============================================================

CREATE TABLE admin_password_reset_token (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  admin_user_id BIGINT NOT NULL REFERENCES admin_user(id) ON DELETE CASCADE,
  token_hash VARCHAR(64),
  expires_at TIMESTAMPTZ,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX uq_admin_reset_token_hash
  ON admin_password_reset_token (token_hash)
  WHERE token_hash IS NOT NULL;
CREATE INDEX idx_admin_reset_token_user
  ON admin_password_reset_token (admin_user_id, created_at DESC);

CREATE TABLE admin_password_reset_request (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  admin_user_id BIGINT REFERENCES admin_user(id) ON DELETE SET NULL,
  email VARCHAR(255) NOT NULL,
  ip_address VARCHAR(64),
  requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_admin_reset_request_user
  ON admin_password_reset_request (admin_user_id, requested_at DESC);
CREATE INDEX idx_admin_reset_request_ip
  ON admin_password_reset_request (ip_address, requested_at DESC);

-- ============================================================
-- AUDITORÍA
-- ============================================================

CREATE TABLE admin_audit_log (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  admin_user_id BIGINT REFERENCES admin_user(id) ON DELETE SET NULL,
  actor_username VARCHAR(60),
  action VARCHAR(60) NOT NULL,
  target_type VARCHAR(40),
  target_id VARCHAR(80),
  details TEXT,
  ip_address VARCHAR(64),
  user_agent VARCHAR(500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_admin_audit_created
  ON admin_audit_log (created_at DESC);
CREATE INDEX idx_admin_audit_actor
  ON admin_audit_log (admin_user_id, created_at DESC);
CREATE INDEX idx_admin_audit_action
  ON admin_audit_log (action, created_at DESC);

-- ============================================================
-- AJUSTES DEL SISTEMA
-- ============================================================

CREATE TABLE admin_system_setting (
  setting_key VARCHAR(80) PRIMARY KEY,
  setting_value TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================
-- COLA DE CORREO
-- ============================================================

CREATE TABLE email_outbox (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  kind VARCHAR(40) NOT NULL,
  recipient VARCHAR(255) NOT NULL,
  subject VARCHAR(255) NOT NULL,
  payload TEXT,
  status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING','PROCESSING','SENT','FAILED','CANCELLED')),
  attempts INTEGER NOT NULL DEFAULT 0,
  next_attempt_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_error VARCHAR(1000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  sent_at TIMESTAMPTZ
);

CREATE INDEX idx_email_outbox_due
  ON email_outbox (status, next_attempt_at);

-- ============================================================
-- VERSIONADO DE IMÁGENES
-- ============================================================

ALTER TABLE image_asset
  ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- ============================================================
-- ÍNDICES DE BÚSQUEDA
-- ============================================================

CREATE INDEX idx_media_title_trgm
  ON media USING GIN (LOWER(title) gin_trgm_ops);
CREATE INDEX idx_media_original_title_trgm
  ON media USING GIN (LOWER(original_title) gin_trgm_ops);
CREATE INDEX idx_media_synopsis_trgm
  ON media USING GIN (LOWER(synopsis) gin_trgm_ops);
CREATE INDEX idx_episode_title_trgm
  ON episode USING GIN (LOWER(title) gin_trgm_ops);

-- Índice para acelerar la búsqueda de medios por género sin duplicados.
CREATE INDEX idx_media_genre_cover
  ON media_genre (genre_id, media_id);

-- ============================================================
-- CLAVES INTERNAS
-- ============================================================

INSERT INTO admin_system_setting (setting_key, setting_value)
VALUES
  ('bootstrap.version', '1'),
  ('primary_registration.completed', 'false');
