-- Downgrade script for migration 001
-- Reverts all changes from 001_initial_schema.sql
-- Tables dropped in REVERSE order of creation (respecting foreign key dependencies)

-- Drop indexes first (if they still exist)
DROP INDEX IF EXISTS idx_sessions_user_id ON sessions;
DROP INDEX IF EXISTS idx_users_email ON users;

-- Drop tables in reverse order (drop dependent tables first)
DROP TABLE IF EXISTS sessions;
DROP TABLE IF EXISTS users;

-- Remove version record
DELETE FROM schema_versions WHERE version = 1;
