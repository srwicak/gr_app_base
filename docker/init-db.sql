-- PostgreSQL initialization script
-- This runs on first container start

-- Create databases (Postgres does not support IF NOT EXISTS for CREATE DATABASE)
-- Note: This script only runs on fresh volume, so no need to check existence.
CREATE DATABASE gr_app_development;
CREATE DATABASE gr_app_test;
CREATE DATABASE gr_app_production;

-- Enable required extensions for Development
\c gr_app_development;
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable required extensions for Test
\c gr_app_test;
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";