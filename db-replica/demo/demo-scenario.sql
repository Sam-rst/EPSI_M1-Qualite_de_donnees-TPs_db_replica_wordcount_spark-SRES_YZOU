-- =============================================================================
-- SCENARIO DE DEMO - Replication PostgreSQL
-- =============================================================================
-- Prerequis : docker compose up -d (attendre ~15s que la replication s'etablisse)
-- =============================================================================


-- =============================================================================
-- ETAPE 1 : Verifier que les donnees initiales sont repliquees
-- =============================================================================

-- Sur le MASTER (port 5432) :
-- docker exec -it pg_master psql -U postgres -d demo

SELECT count(*) AS nb_users FROM users;
-- Resultat attendu : 10

SELECT count(*) AS nb_orders FROM orders;
-- Resultat attendu : 20

-- Sur le REPLICA (port 5433) :
-- docker exec -it pg_replica psql -U postgres -d demo

SELECT count(*) AS nb_users FROM users;
-- Resultat attendu : 10 (les memes donnees que le master)

SELECT count(*) AS nb_orders FROM orders;
-- Resultat attendu : 20


-- =============================================================================
-- ETAPE 2 : Inserer des donnees sur le master et verifier la replication
-- =============================================================================

-- Sur le MASTER :
-- docker exec -it pg_master psql -U postgres -d demo

INSERT INTO users (name, email)
VALUES ('Nouvel Utilisateur', 'nouveau@example.com');

SELECT * FROM users WHERE email = 'nouveau@example.com';

-- Sur le REPLICA (verifier que la ligne est apparue) :
-- docker exec -it pg_replica psql -U postgres -d demo

SELECT * FROM users WHERE email = 'nouveau@example.com';
-- Resultat attendu : la ligne inseree sur le master apparait ici


-- =============================================================================
-- ETAPE 3 : Prouver que le replica est en lecture seule
-- =============================================================================

-- Sur le REPLICA :
-- docker exec -it pg_replica psql -U postgres -d demo

INSERT INTO users (name, email)
VALUES ('Tentative Ecriture', 'tentative@example.com');

-- Resultat attendu : ERREUR
-- ERROR: cannot execute INSERT in a read-only transaction


-- =============================================================================
-- ETAPE 4 : Observer l'etat de la replication
-- =============================================================================

-- Sur le MASTER :
-- docker exec -it pg_master psql -U postgres -d demo

-- Vue d'ensemble de la replication
SELECT
    client_addr,
    state,
    sent_lsn,
    write_lsn,
    flush_lsn,
    replay_lsn,
    sync_state
FROM pg_stat_replication;

-- Calculer le lag de replication (en octets)
SELECT
    client_addr,
    pg_wal_lsn_diff(sent_lsn, replay_lsn) AS replication_lag_bytes
FROM pg_stat_replication;

-- Sur le REPLICA, verifier le statut de recovery :
-- docker exec -it pg_replica psql -U postgres -d demo

SELECT pg_is_in_recovery();
-- Resultat attendu : true (le replica est en mode recovery/standby)

SELECT pg_last_wal_receive_lsn(), pg_last_wal_replay_lsn();


-- =============================================================================
-- ETAPE 5 : Scenario de FAILOVER
-- =============================================================================

-- 5a. Arreter le master pour simuler une panne
-- (dans un terminal) :
-- docker stop pg_master

-- 5b. Promouvoir le replica en nouveau master
-- docker exec -it pg_replica psql -U postgres -d demo

SELECT pg_promote();
-- Resultat attendu : true

-- Attendre quelques secondes, puis verifier :
SELECT pg_is_in_recovery();
-- Resultat attendu : false (le replica est devenu un master)

-- 5c. Verifier que l'ancien replica accepte maintenant les ecritures
-- docker exec -it pg_replica psql -U postgres -d demo

INSERT INTO users (name, email)
VALUES ('Ecrit Apres Failover', 'failover@example.com');

SELECT * FROM users WHERE email = 'failover@example.com';
-- Resultat attendu : la ligne est inseree avec succes !

-- Le replica est maintenant promu en master autonome.


-- =============================================================================
-- NETTOYAGE
-- =============================================================================
-- docker compose down -v
-- Cela supprime les conteneurs ET les volumes (donnees)
