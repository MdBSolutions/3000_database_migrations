-- Undo script for migration V001__initial_schema
-- Reverts all changes from V001__initial_schema.sql
-- Tables dropped in REVERSE order of creation (respecting foreign key dependencies)
-- Flyway handles version tracking via flyway_schema_history

-- Drop indexes first (if they still exist)
DROP INDEX IF EXISTS idx_sessions_user_id ON sessions;
DROP INDEX IF EXISTS idx_users_email ON users;

-- Drop tables in reverse order (drop dependent tables first)
DROP TABLE IF EXISTS sessions;
DROP TABLE IF EXISTS users;
