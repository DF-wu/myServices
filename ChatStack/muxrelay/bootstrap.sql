-- Run once through psql as a cluster administrator, outside a transaction.
\set ON_ERROR_STOP on
CREATE ROLE muxrelay LOGIN;
\password muxrelay
CREATE DATABASE muxrelay OWNER muxrelay TEMPLATE template0;
REVOKE CONNECT, TEMPORARY ON DATABASE muxrelay FROM PUBLIC;
ALTER DATABASE muxrelay SET timezone TO 'UTC';
