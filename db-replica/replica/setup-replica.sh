#!/bin/bash
set -e

echo "=== Configuration du Replica ==="

# Attendre que le master soit pret
echo "Attente du master..."
until PGPASSWORD=postgres pg_isready -h pg_master -p 5432 -U postgres; do
    echo "Le master n'est pas encore pret, nouvelle tentative dans 2s..."
    sleep 2
done
echo "Master disponible !"

# Variable PGDATA par defaut dans l'image postgres
export PGDATA=${PGDATA:-/var/lib/postgresql/data}

# Verifier si le replica a deja ete initialise
if [ -f "$PGDATA/PG_VERSION" ] && [ -f "$PGDATA/standby.signal" ]; then
    echo "Replica deja initialise, demarrage de PostgreSQL..."
    chown -R postgres:postgres "$PGDATA"
    exec gosu postgres postgres
fi

# Nettoyer le repertoire de donnees
echo "Nettoyage du repertoire de donnees..."
rm -rf "$PGDATA"/*

# Copier les donnees du master via pg_basebackup
echo "Execution de pg_basebackup depuis le master..."
PGPASSWORD=replicator_password gosu postgres pg_basebackup \
    -h pg_master \
    -p 5432 \
    -U replicator \
    -D "$PGDATA" \
    -Fp -Xs -P -R

# Le flag -R de pg_basebackup cree automatiquement :
#   - standby.signal
#   - primary_conninfo dans postgresql.auto.conf
# On ajoute le slot de replication
cat >> "$PGDATA/postgresql.auto.conf" <<EOF
primary_slot_name = 'replica_slot'
EOF

# Creer le slot de replication sur le master
echo "Creation du replication slot sur le master..."
PGPASSWORD=postgres psql -h pg_master -p 5432 -U postgres -c \
    "SELECT pg_create_physical_replication_slot('replica_slot', true);" 2>/dev/null || \
    echo "Le slot existe deja ou erreur ignoree."

# Ajuster les permissions
chown -R postgres:postgres "$PGDATA"
chmod 0700 "$PGDATA"

echo "=== Replica configure, demarrage de PostgreSQL en mode standby ==="
exec gosu postgres postgres
