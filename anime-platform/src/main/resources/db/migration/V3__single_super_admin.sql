-- ============================================================
-- AnimeDB · un único SUPER_ADMIN, esté activo o no
-- ============================================================
-- La V2 solo impedía que hubiera dos superadministradores activos.
-- El servicio ya no permite desactivar al superadministrador, pero este
-- índice lo garantiza también a nivel de base de datos y evita que una
-- inserción manual o una migración futura introduzca un duplicado inactivo.
--
-- En bases nuevas se aplican V2 y después V3. En bases que ya tenían V2,
-- esta migración sustituye el índice por la versión estricta.

DROP INDEX IF EXISTS uq_admin_single_super_admin;

CREATE UNIQUE INDEX uq_admin_single_super_admin
  ON admin_user (role_code)
  WHERE role_code = 'SUPER_ADMIN';
