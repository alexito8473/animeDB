-- ============================================================
-- AnimeDB · gestión de cuentas de usuario desde administración
-- ------------------------------------------------------------
-- Añade el cambio obligatorio de contraseña, la fecha del último
-- cambio de contraseña y la versión de sesión de las cuentas
-- públicas, además del permiso ACCOUNT_MANAGE para los niveles
-- 100 (SUPER_ADMIN) y 80 (ADMIN_PRIMARY).
-- ============================================================

ALTER TABLE account
  ADD COLUMN must_change_password BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN password_changed_at TIMESTAMPTZ,
  ADD COLUMN session_version INTEGER NOT NULL DEFAULT 0;

CREATE INDEX idx_account_status_created
  ON account (status, created_at DESC);
CREATE INDEX idx_account_email_trgm
  ON account USING GIN (LOWER(email) gin_trgm_ops);
CREATE INDEX idx_account_name_trgm
  ON account USING GIN (LOWER(COALESCE(account_name, '')) gin_trgm_ops);

INSERT INTO admin_permission (code, description) VALUES
  ('ACCOUNT_MANAGE', 'Consultar, editar, suspender y restablecer cuentas de usuario.');

INSERT INTO admin_role_permission (role_code, permission_code) VALUES
  ('SUPER_ADMIN',   'ACCOUNT_MANAGE'),
  ('ADMIN_PRIMARY', 'ACCOUNT_MANAGE');
