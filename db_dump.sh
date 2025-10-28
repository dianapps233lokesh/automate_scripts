#!/bin/bash

# Exit on error
set -e

# Production DB credentials
PROD_DB_HOST=""
PROD_DB_USER=""
PROD_DB_NAME=""
PROD_DB_PASSWORD=""

# Local DB credentials
LOCAL_DB_HOST="localhost"
LOCAL_DB_USER="postgres"
LOCAL_DB_NAME="zuumm_local"
LOCAL_DB_PASSWORD="admin@123"

# PostgreSQL bin path
PG_BIN_PATH="/opt/homebrew/Cellar/postgresql@17/17.6/bin"

# Dump file
DUMP_FILE="prod_dump.sql"

# Dump the production database
echo "Dumping production database..."
export PGPASSWORD=$PROD_DB_PASSWORD
$PG_BIN_PATH/pg_dump -h $PROD_DB_HOST -U $PROD_DB_USER -d $PROD_DB_NAME -p 5432 > $DUMP_FILE
unset PGPASSWORD

# Terminate connections to local database
echo "Terminating connections to local database..."
export PGPASSWORD=$LOCAL_DB_PASSWORD
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d postgres -c "SELECT pg_terminate_backend(pg_stat_activity.pid) FROM pg_stat_activity WHERE pg_stat_activity.datname = '$LOCAL_DB_NAME' AND pid <> pg_backend_pid();"

# Drop and recreate the local database
echo "Recreating local database..."
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d postgres -c "DROP DATABASE IF EXISTS $LOCAL_DB_NAME;"
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d postgres -c "CREATE DATABASE $LOCAL_DB_NAME;"

# Restore the database
echo "Restoring database..."
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d $LOCAL_DB_NAME < $DUMP_FILE

# Fix ownership issues
echo "Fixing ownership..."
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d $LOCAL_DB_NAME -c "CREATE ROLE $PROD_DB_USER;"
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d $LOCAL_DB_NAME -c "REASSIGN OWNED BY $PROD_DB_USER TO $LOCAL_DB_USER;"
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d $LOCAL_DB_NAME -c "DROP ROLE $PROD_DB_USER;"

# Grant privileges
echo "Granting privileges..."
$PG_BIN_PATH/psql -h $LOCAL_DB_HOST -U $LOCAL_DB_USER -d $LOCAL_DB_NAME -c "GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO $LOCAL_DB_USER;"
unset PGPASSWORD

# Remove dump file
echo "Cleaning up..."
rm $DUMP_FILE

echo "Database sync complete!"
