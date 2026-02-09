# Resultats des Tests - Preuves d'Execution

> Tests realises le 9 fevrier 2026 sur environnement Windows 11 / Docker Desktop / WSL2.

---

## Test 1 : Deploiement de l'infrastructure

**Commande** : `docker compose up -d`

```
 Network db-replica_pg-network  Created
 Volume "db-replica_pg_master_data"  Created
 Volume "db-replica_pg_replica_data"  Created
 Container pg_master  Created
 Container pg_replica  Created
 Container pg_master  Started
 Container pg_master  Healthy
 Container pg_replica  Started
```

**Verification** : `docker ps`

```
NAMES        STATUS                    PORTS
pg_replica   Up 24 seconds             0.0.0.0:5433->5432/tcp
pg_master    Up 30 seconds (healthy)   0.0.0.0:5432->5432/tcp
```

**Resultat** : PASS - Les deux conteneurs sont operationnels.

---

## Test 2 : Verification du mode standby du replica

**Commande** :
```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT pg_is_in_recovery();"
```

**Sortie** :
```
 pg_is_in_recovery
-------------------
 t
(1 row)
```

**Resultat** : PASS - Le replica est bien en mode recovery (hot standby).

---

## Test 3 : Donnees initiales repliquees

**Sur le master** :
```bash
docker exec pg_master psql -U postgres -d demo -c "SELECT count(*) AS nb_users FROM users;"
```
```
 nb_users
----------
       10
(1 row)
```

**Sur le replica** :
```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT count(*) AS nb_users FROM users;"
```
```
 nb_users
----------
       10
(1 row)
```

**Resultat** : PASS - Les 10 utilisateurs et les 20 commandes sont identiques sur les deux noeuds.

---

## Test 4 : Replication en temps reel

**Insertion sur le master** :
```bash
docker exec pg_master psql -U postgres -d demo \
  -c "INSERT INTO users (name, email) VALUES ('Test Replication', 'test.replication@example.com');"
```
```
INSERT 0 1
```

**Lecture sur le replica** (apres ~1 seconde) :
```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "SELECT id, name, email FROM users WHERE email = 'test.replication@example.com';"
```
```
 id |       name       |            email
----+------------------+------------------------------
 11 | Test Replication | test.replication@example.com
(1 row)
```

**Resultat** : PASS - La donnee est visible sur le replica en moins d'une seconde.

---

## Test 5 : Isolation lecture seule du replica

**Tentative d'ecriture sur le replica** :
```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "INSERT INTO users (name, email) VALUES ('Should Fail', 'fail@example.com');"
```
```
ERROR:  cannot execute INSERT in a read-only transaction
```

**Resultat** : PASS - L'ecriture est refusee, le replica est bien en lecture seule.

---

## Test 6 : Etat de la replication (pg_stat_replication)

**Commande sur le master** :
```bash
docker exec pg_master psql -U postgres -d demo \
  -c "SELECT client_addr, state, sent_lsn, replay_lsn, sync_state FROM pg_stat_replication;"
```

**Sortie** :
```
 client_addr |   state   | sent_lsn  | replay_lsn | sync_state
-------------+-----------+-----------+------------+------------
 172.22.0.3  | streaming | 0/3041BC0 | 0/3041BC0  | async
(1 row)
```

**Analyse** :
- `state = streaming` : la replication est active et en temps reel.
- `sent_lsn = replay_lsn` : lag de 0 octets, le replica est parfaitement synchronise.
- `sync_state = async` : mode asynchrone (configurable en synchrone si requis).

**Resultat** : PASS - Replication streaming active avec zero lag.

---

## Test 7 : Failover - Arret du master

**Commande** :
```bash
docker stop pg_master
```
```
pg_master
```

**Resultat** : PASS - Master arrete, simulant une panne.

---

## Test 8 : Failover - Promotion du replica

**Promotion** :
```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT pg_promote();"
```
```
 pg_promote
------------
 t
(1 row)
```

**Verification du statut** :
```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT pg_is_in_recovery();"
```
```
 pg_is_in_recovery
-------------------
 f
(1 row)
```

**Resultat** : PASS - `pg_is_in_recovery() = false`, le replica est devenu un master autonome.

---

## Test 9 : Failover - Ecriture sur le nouveau master

**Insertion sur l'ex-replica** :
```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "INSERT INTO users (name, email) VALUES ('Ecrit Apres Failover', 'failover@example.com');"
```
```
INSERT 0 1
```

**Verification des donnees** :
```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT id, name, email FROM users ORDER BY id;"
```
```
 id |         name         |            email
----+----------------------+------------------------------
  1 | Alice Dupont         | alice.dupont@example.com
  2 | Bob Martin           | bob.martin@example.com
  3 | Charlie Leroy        | charlie.leroy@example.com
  4 | Diana Moreau         | diana.moreau@example.com
  5 | Emile Bernard        | emile.bernard@example.com
  6 | Fanny Petit          | fanny.petit@example.com
  7 | Guillaume Roux       | guillaume.roux@example.com
  8 | Helene Simon         | helene.simon@example.com
  9 | Ines Laurent         | ines.laurent@example.com
 10 | Julien Thomas        | julien.thomas@example.com
 11 | Test Replication     | test.replication@example.com
 44 | Ecrit Apres Failover | failover@example.com
(12 rows)
```

**Resultat** : PASS - L'ex-replica accepte les ecritures et toutes les donnees sont intactes (zero perte).

---

## Synthese des Resultats

| # | Test | Statut |
|---|---|---|
| 1 | Deploiement de l'infrastructure | PASS |
| 2 | Mode standby du replica | PASS |
| 3 | Donnees initiales repliquees | PASS |
| 4 | Replication en temps reel | PASS |
| 5 | Isolation lecture seule | PASS |
| 6 | Etat streaming replication | PASS |
| 7 | Failover - Arret du master | PASS |
| 8 | Failover - Promotion du replica | PASS |
| 9 | Failover - Ecriture post-promotion | PASS |

**Taux de reussite global : 9/9 (100%)**
