# Guide Technique - Replication PostgreSQL

---

## 1. Prerequis

| Outil | Version minimale | Verification |
|---|---|---|
| Docker | 24+ | `docker --version` |
| Docker Compose | v2+ | `docker compose version` |
| Espace disque | ~500 Mo | Pour les images et volumes |

Aucune installation de PostgreSQL en local n'est necessaire.

---

## 2. Structure du Projet

```
db-replica/
├── docker-compose.yml            # Orchestration des conteneurs
├── master/
│   ├── pg_hba.conf               # Regles d'authentification (replication)
│   ├── setup-master.sh           # Script d'initialisation du master
│   └── init.sql                  # Schema + donnees fictives
├── replica/
│   └── setup-replica.sh          # Script d'initialisation du replica
└── demo/
    └── demo-scenario.sql         # Requetes SQL pour la demonstration
```

---

## 3. Detail des Fichiers de Configuration

### 3.1 `docker-compose.yml`

**Deux services** sont definis :

**pg_master** :
- Image : `postgres:16`
- Port expose : `5432` (lecture/ecriture)
- Healthcheck : `pg_isready` toutes les 5s
- Volumes montes :
  - `setup-master.sh` dans `/docker-entrypoint-initdb.d/` (execute au 1er demarrage)
  - `init.sql` dans `/docker-entrypoint-initdb.d/` (execute apres setup)
  - `pg_hba.conf` dans `/tmp/` (copie par le script setup)

**pg_replica** :
- Image : `postgres:16`
- Port expose : `5433`
- Entrypoint personnalise : `/bin/bash /setup-replica.sh`
- Demarre uniquement quand le master est `healthy` (`depends_on` + `condition`)

**Reseau** : bridge dedie `pg-network` pour l'isolation.

### 3.2 `master/pg_hba.conf`

Fichier de controle d'acces PostgreSQL. Configuration cle :

```
host    replication     replicator      0.0.0.0/0               md5
```

Cette ligne autorise l'utilisateur `replicator` a se connecter depuis n'importe quelle adresse du reseau Docker pour la replication, avec authentification par mot de passe.

### 3.3 `master/setup-master.sh`

Execute une seule fois au premier demarrage du master :

1. **Copie** `pg_hba.conf` dans `$PGDATA` pour remplacer la config par defaut.
2. **Configure** les parametres WAL dans `postgresql.conf` :
   - `wal_level = replica` : active la generation des WAL necessaires a la replication.
   - `max_wal_senders = 3` : nombre max de connexions de replication simultanees.
   - `wal_keep_size = 64MB` : taille des WAL conserves pour les replicas en retard.
   - `hot_standby = on` : autorise les requetes de lecture sur les replicas.
3. **Cree** le role `replicator` avec les privileges `REPLICATION LOGIN`.

### 3.4 `master/init.sql`

Schema de la base de demonstration `demo` :

- **Table `users`** : id (serial PK), name, email (unique), created_at
- **Table `orders`** : id (serial PK), user_id (FK vers users), product, amount, created_at
- **Donnees** : 10 utilisateurs + 20 commandes fictives

### 3.5 `replica/setup-replica.sh`

Script d'initialisation du replica, execute a chaque demarrage :

1. **Attente** du master via `pg_isready` (boucle avec retry toutes les 2s).
2. **Detection** : si le replica est deja initialise (`PG_VERSION` + `standby.signal` existent), demarre directement PostgreSQL.
3. **Sinon** (premier demarrage) :
   - Nettoie `$PGDATA`
   - Execute `pg_basebackup` pour copier l'integralite des donnees du master
   - Le flag `-R` genere automatiquement `standby.signal` et `primary_conninfo`
   - Ajoute `primary_slot_name` pour utiliser le slot de replication
   - Cree le slot `replica_slot` sur le master
4. **Demarre** PostgreSQL sous l'utilisateur `postgres` via `gosu`.

---

## 4. Commandes d'Exploitation

### Deploiement

```bash
# Lancer l'infrastructure
docker compose up -d

# Suivre les logs en temps reel
docker compose logs -f

# Suivre les logs d'un seul service
docker compose logs -f pg_replica
```

### Verification

```bash
# Etat des conteneurs
docker ps

# Verifier que le replica est en mode standby
docker exec pg_replica psql -U postgres -d demo -c "SELECT pg_is_in_recovery();"

# Voir l'etat de la replication (sur le master)
docker exec pg_master psql -U postgres -d demo \
  -c "SELECT client_addr, state, sent_lsn, replay_lsn, sync_state FROM pg_stat_replication;"

# Calculer le lag en octets
docker exec pg_master psql -U postgres -d demo \
  -c "SELECT client_addr, pg_wal_lsn_diff(sent_lsn, replay_lsn) AS lag_bytes FROM pg_stat_replication;"
```

### Connexion aux bases

```bash
# Se connecter au master
docker exec -it pg_master psql -U postgres -d demo

# Se connecter au replica
docker exec -it pg_replica psql -U postgres -d demo
```

### Failover

```bash
# 1. Arreter le master
docker stop pg_master

# 2. Promouvoir le replica
docker exec pg_replica psql -U postgres -c "SELECT pg_promote();"

# 3. Verifier la promotion
docker exec pg_replica psql -U postgres -c "SELECT pg_is_in_recovery();"
# Resultat attendu : false
```

### Nettoyage

```bash
# Arreter et supprimer conteneurs + volumes
docker compose down -v
```
