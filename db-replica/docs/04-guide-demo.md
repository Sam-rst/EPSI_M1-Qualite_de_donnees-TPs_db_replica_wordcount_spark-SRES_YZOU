# Guide de Demonstration Live

> Ce guide est concu pour etre suivi pas-a-pas lors d'une presentation live.
> Duree estimee : 10-15 minutes.

---

## Preparation (avant la demo)

```bash
# Se placer dans le repertoire du projet
cd db-replica

# S'assurer que Docker est lance
docker info > /dev/null 2>&1 && echo "Docker OK" || echo "Docker non demarre"

# Nettoyer tout etat precedent
docker compose down -v 2>/dev/null
```

---

## Partie 1 : Deploiement (2 min)

### 1.1 Lancer l'infrastructure

```bash
docker compose up -d
```

> **Point pedagogique** : expliquer que Docker Compose orchestre 2 conteneurs PostgreSQL sur un reseau isole. Le master demarre en premier, le replica attend qu'il soit "healthy" avant de lancer `pg_basebackup`.

### 1.2 Verifier l'etat

```bash
docker ps
```

Montrer que les deux conteneurs sont `Up` et que le master est `healthy`.

### 1.3 Verifier le mode standby

```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT pg_is_in_recovery();"
```

> **Resultat attendu** : `t` (true). Expliquer que `pg_is_in_recovery()` retourne `true` quand PostgreSQL est en mode standby/replica.

---

## Partie 2 : Verification de la replication initiale (2 min)

### 2.1 Compter les donnees sur le master

```bash
docker exec pg_master psql -U postgres -d demo -c "SELECT count(*) FROM users;"
docker exec pg_master psql -U postgres -d demo -c "SELECT count(*) FROM orders;"
```

### 2.2 Compter les donnees sur le replica

```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT count(*) FROM users;"
docker exec pg_replica psql -U postgres -d demo -c "SELECT count(*) FROM orders;"
```

> **Point pedagogique** : les donnees chargees au demarrage du master (via `init.sql`) ont ete automatiquement repliquees via `pg_basebackup`. Les deux noeuds sont identiques.

---

## Partie 3 : Replication en temps reel (3 min)

### 3.1 Inserer une nouvelle ligne sur le master

```bash
docker exec pg_master psql -U postgres -d demo \
  -c "INSERT INTO users (name, email) VALUES ('Demo Live', 'demo.live@example.com');"
```

### 3.2 Lire immediatement sur le replica

```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "SELECT id, name, email FROM users WHERE email = 'demo.live@example.com';"
```

> **Point pedagogique** : la donnee est disponible quasi-instantanement sur le replica grace au streaming des WAL (Write-Ahead Logs). Le lag est typiquement de l'ordre de la milliseconde.

### 3.3 Observer l'etat de la replication

```bash
docker exec pg_master psql -U postgres -d demo \
  -c "SELECT client_addr, state, sent_lsn, replay_lsn,
      pg_wal_lsn_diff(sent_lsn, replay_lsn) AS lag_bytes
      FROM pg_stat_replication;"
```

> **Point pedagogique** : `sent_lsn = replay_lsn` signifie zero lag. `state = streaming` confirme que la replication est active et continue.

---

## Partie 4 : Isolation lecture/ecriture (2 min)

### 4.1 Tenter une ecriture sur le replica

```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "INSERT INTO users (name, email) VALUES ('Interdit', 'interdit@example.com');"
```

> **Resultat attendu** : `ERROR: cannot execute INSERT in a read-only transaction`

> **Point pedagogique** : le replica est en hot standby, ce qui signifie qu'il accepte les connexions et les requetes SELECT, mais refuse toute modification (INSERT, UPDATE, DELETE, DDL). Cela garantit l'integrite du flux de replication.

---

## Partie 5 : Failover (5 min)

### 5.1 Simuler une panne du master

```bash
docker stop pg_master
```

> **Point pedagogique** : dans un scenario reel, cette panne pourrait etre un crash serveur, une perte reseau ou une defaillance materielle.

### 5.2 Verifier que le replica est toujours accessible

```bash
docker exec pg_replica psql -U postgres -d demo -c "SELECT count(*) FROM users;"
```

> **Point pedagogique** : meme si le master est down, le replica reste accessible en lecture. Les donnees ne sont pas perdues.

### 5.3 Promouvoir le replica en nouveau master

```bash
docker exec pg_replica psql -U postgres -c "SELECT pg_promote();"
```

> **Resultat attendu** : `t` (true)

### 5.4 Verifier la promotion

```bash
docker exec pg_replica psql -U postgres -c "SELECT pg_is_in_recovery();"
```

> **Resultat attendu** : `f` (false). Le replica n'est plus en recovery, il est devenu un serveur primaire autonome.

### 5.5 Ecrire sur le nouveau master

```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "INSERT INTO users (name, email) VALUES ('Apres Failover', 'apres.failover@example.com');"
```

```bash
docker exec pg_replica psql -U postgres -d demo \
  -c "SELECT id, name, email FROM users ORDER BY id;"
```

> **Point pedagogique** : l'ex-replica est maintenant un master complet. Toutes les donnees sont intactes, aucune perte. En production, un outil comme **Patroni** ou **repmgr** automatiserait cette promotion.

---

## Conclusion de la demo

Points cles a synthetiser :

1. **Replication transparente** : les donnees sont synchronisees automatiquement via les WAL.
2. **Scalabilite en lecture** : le replica peut servir les requetes SELECT, delestant le master.
3. **Haute disponibilite** : en cas de panne, le failover est operationnel en quelques secondes.
4. **Zero perte de donnees** : toutes les transactions committees sont preservees.

---

## Nettoyage

```bash
docker compose down -v
```
