#!/bin/bash
set -e

echo "=== Configuration du Master pour la replication ==="

# Copier le pg_hba.conf personnalise
cp /tmp/pg_hba.conf "$PGDATA/pg_hba.conf"

# Configurer les parametres de replication dans postgresql.conf
cat >> "$PGDATA/postgresql.conf" <<EOF

# --- Replication Settings ---
wal_level = replica
max_wal_senders = 3
wal_keep_size = 64MB
hot_standby = on
EOF

# Creer le role de replication
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD 'replicator_password';
EOSQL

echo "=== Master configure avec succes ==="
