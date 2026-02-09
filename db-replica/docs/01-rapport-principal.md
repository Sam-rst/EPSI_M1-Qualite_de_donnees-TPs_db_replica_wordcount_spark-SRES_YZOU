# Proof of Concept - Replication de Base de Donnees PostgreSQL

| | |
|---|---|
| **Projet** | POC Replication SQL - Haute Disponibilite |
| **Client** | EPSI - Module Qualite des Donnees (M1) |
| **Version** | 1.0 |
| **Date** | 09 fevrier 2026 |
| **Statut** | Valide - Tests concluants |

---

## 1. Executive Summary

Ce document presente les resultats du Proof of Concept (POC) realise pour demontrer la faisabilite d'une architecture de replication de base de donnees SQL en environnement conteneurise.

**L'ensemble des tests ont ete executes avec succes**, validant les trois objectifs cles :

- **Replication en temps reel** : les donnees inserees sur le serveur principal sont disponibles sur le replica en moins d'une seconde, avec zero perte de donnees.
- **Isolation lecture/ecriture** : le replica refuse categoriquement toute operation d'ecriture, garantissant l'integrite du flux de replication.
- **Failover operationnel** : en cas de panne du serveur principal, le replica peut etre promu en nouveau master en moins de 5 secondes, sans perte de donnees.

Ce POC constitue une base solide pour un deploiement en environnement de pre-production.

---

## 2. Contexte et Objectifs

### 2.1 Problematique

Dans un contexte ou la disponibilite des donnees est critique, une architecture mono-serveur presente des risques majeurs :

- **Point de defaillance unique (SPOF)** : la perte du serveur entraine une indisponibilite totale.
- **Goulot d'etranglement** : les requetes de lecture et d'ecriture partagent les memes ressources.
- **Absence de plan de reprise** : aucun mecanisme de basculement en cas d'incident.

### 2.2 Objectifs du POC

| # | Objectif | Critere de succes |
|---|---|---|
| 1 | Deployer une architecture Master-Replica | 2 instances PostgreSQL communiquant via streaming replication |
| 2 | Valider la replication en temps reel | Donnee inseree sur le master visible sur le replica en < 1s |
| 3 | Garantir l'isolation lecture/ecriture | Toute ecriture sur le replica doit etre refusee |
| 4 | Demontrer le failover | Promotion du replica en master autonome fonctionnel |
| 5 | Reproductibilite | Deploiement automatise via Docker Compose |

---

## 3. Architecture Deployee

### 3.1 Schema d'architecture

```
    +--------------------------------------------------+
    |              Reseau Docker (bridge)               |
    |                                                   |
    |   +------------------+    +------------------+    |
    |   |   pg_master      |    |   pg_replica     |    |
    |   |   PostgreSQL 16  |    |   PostgreSQL 16  |    |
    |   |                  |    |                  |    |
    |   |   Role: PRIMARY  |    |   Role: STANDBY  |    |
    |   |   Mode: R/W      |    |   Mode: R/O      |    |
    |   |   Port: 5432     |    |   Port: 5433     |    |
    |   +--------+---------+    +--------+---------+    |
    |            |          WAL Stream          |        |
    |            +----------->-----------------+        |
    |                                                   |
    +--------------------------------------------------+
```

### 3.2 Flux de donnees

1. L'application ecrit sur le **master** (port 5432).
2. PostgreSQL genere des **Write-Ahead Logs (WAL)** pour chaque transaction.
3. Les WAL sont transmis en continu au **replica** via **streaming replication**.
4. Le replica rejoue les WAL et rend les donnees disponibles en **lecture seule** (port 5433).

### 3.3 Composants

| Composant | Technologie | Role |
|---|---|---|
| Serveur principal | PostgreSQL 16 | Ecriture + Lecture |
| Serveur replica | PostgreSQL 16 | Lecture seule (hot standby) |
| Orchestration | Docker Compose | Deploiement automatise |
| Replication | Streaming (WAL) | Synchronisation en temps reel |

---

## 4. Choix Techniques et Justifications

### 4.1 PostgreSQL 16

- SGBD open-source le plus avance pour les fonctionnalites de replication native.
- Streaming replication integree sans outils tiers.
- Support natif du hot standby (lecture sur le replica pendant la replication).
- Mecanisme de promotion integre (`pg_promote()`).

### 4.2 Streaming Replication (vs Logical Replication)

| Critere | Streaming (choisi) | Logical |
|---|---|---|
| Niveau | Physique (WAL) | Logique (ligne par ligne) |
| Performance | Excellente | Bonne |
| Complexite | Faible | Moyenne |
| Failover | Natif | Manuel |
| Cas d'usage | Replica identique | Replication selective |

La **streaming replication** a ete retenue pour sa simplicite de mise en oeuvre, ses performances superieures et son support natif du failover — criteres alignes avec les objectifs du POC.

### 4.3 Docker Compose

- **Reproductibilite** : `docker compose up -d` suffit a deployer l'ensemble.
- **Isolation** : chaque instance s'execute dans son propre conteneur.
- **Portabilite** : fonctionne sur Windows, macOS et Linux sans modification.

---

## 5. Resultats des Tests

L'ensemble des tests ont ete executes le 9 fevrier 2026. Les sorties terminal detaillees sont disponibles en annexe (cf. `03-resultats-tests.md`).

### 5.1 Synthese

| Test | Statut | Detail |
|---|---|---|
| Deploiement des conteneurs | PASS | Master healthy, Replica running |
| Donnees initiales repliquees | PASS | 10 users + 20 orders identiques sur les 2 noeuds |
| Replication en temps reel | PASS | INSERT sur master visible sur replica en < 1s |
| Isolation lecture seule | PASS | `ERROR: cannot execute INSERT in a read-only transaction` |
| Etat streaming replication | PASS | `state = streaming`, lag = 0 octets |
| Failover : arret du master | PASS | `docker stop pg_master` execute |
| Failover : promotion replica | PASS | `pg_promote() = true`, `pg_is_in_recovery() = false` |
| Failover : ecriture post-promo | PASS | INSERT sur l'ex-replica reussi |

**Taux de reussite : 8/8 (100%)**

### 5.2 Metriques de replication

```
 client_addr |   state   | sent_lsn  | replay_lsn | sync_state
-------------+-----------+-----------+------------+------------
 172.22.0.3  | streaming | 0/3041BC0 | 0/3041BC0  | async
```

- **Lag de replication** : 0 octets (`sent_lsn = replay_lsn`)
- **Mode** : asynchrone (configurable en synchrone si besoin)
- **Etat** : streaming actif et stable

---

## 6. Scenario de Failover

Le failover a ete teste avec succes selon le protocole suivant :

```
Etat initial          Panne simulee         Promotion             Nouvel etat
+-----------+         +-----------+         +-----------+         +-----------+
| MASTER    |  --->   | MASTER    |  --->   |           |  --->   |           |
| (R/W)     |  stop   | (DOWN)    |         |           |         |           |
+-----------+         +-----------+         +-----------+         +-----------+
+-----------+         +-----------+         +-----------+         +-----------+
| REPLICA   |  --->   | REPLICA   |  --->   | REPLICA   |  --->   | NOUVEAU   |
| (R/O)     |         | (R/O)     |  promote| (R/W)     |         | MASTER    |
+-----------+         +-----------+         +-----------+         +-----------+
```

**Temps de basculement observe** : < 5 secondes entre l'arret du master et la premiere ecriture reussie sur le nouveau master.

---

## 7. Recommandations pour la Production

Ce POC valide la faisabilite. Pour un passage en production, nous recommandons :

| Axe | Recommandation | Priorite |
|---|---|---|
| Haute disponibilite | Ajouter un outil de failover automatique (Patroni, repmgr) | Haute |
| Monitoring | Deployer une supervision du lag de replication (Prometheus + Grafana) | Haute |
| Replication synchrone | Activer `synchronous_commit = on` pour zero data loss garanti | Moyenne |
| Multi-replicas | Ajouter un 2e replica pour la scalabilite en lecture | Moyenne |
| Sauvegardes | Mettre en place pgBackRest pour les backups incrementaux | Haute |
| Securite | Chiffrer les connexions de replication via SSL/TLS | Haute |

---

## 8. Conclusion

Ce Proof of Concept demontre avec succes la mise en place d'une replication PostgreSQL en architecture Master-Replica. Les resultats confirment :

- La **fiabilite** de la streaming replication avec zero lag observe.
- L'**isolation** effective entre les flux de lecture et d'ecriture.
- La **capacite de reprise** en cas de panne, avec un failover operationnel en quelques secondes.
- La **reproductibilite** du deploiement grace a Docker Compose.

Le POC est **concluant** et constitue une base technique solide pour envisager un deploiement en environnement de pre-production.
