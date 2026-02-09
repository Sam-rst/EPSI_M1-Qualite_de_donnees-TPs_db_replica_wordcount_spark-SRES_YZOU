# TP Qualité de Données - EPSI M1

Ce dépôt contient les travaux pratiques pour le module de Qualité de Données. Il est composé de deux projets distincts :

1.  **db-replica** : Mise en place d'une réplication Maître-Esclave avec PostgreSQL.
2.  **spark-wordcount** : Analyse de texte (Word Count) avec PySpark.

## Structure du Projet

```bash
.
├── db-replica/          # Projet de réplication PostgreSQL
│   ├── master/          # Configuration du maître
│   ├── replica/         # Configuration de la réplique
│   └── docker-compose.yml
│
└── spark-wordcount/     # Projet d'analyse PySpark
    ├── data/            # Données d'entrée et de sortie
    ├── src/             # Code source Python
    ├── Dockerfile       # Configuration Docker
    └── docker-compose.yml
```

## 1. Réplication PostgreSQL (db-replica)

Ce projet configure deux instances PostgreSQL via Docker Compose :
-   **pg_master** (Port 5432) : Instance principale en lecture/écriture.
-   **pg_replica** (Port 5433) : Réplique en lecture seule, synchronisée avec le maître.

### Prérequis
-   Docker et Docker Compose installés.

### Lancement
Pour démarrer les conteneurs :

```bash
cd db-replica
docker-compose up -d
```

### Vérification
1.  Connectez-vous au maître (port 5432) pour créer une table et insérer des données.
2.  Connectez-vous à la réplique (port 5433) pour vérifier que les données sont bien synchronisées (en lecture seule).

---

## 2. Spark WordCount (spark-wordcount)

Ce projet utilise Apache Spark (via PySpark) pour compter les occurrences de mots dans un texte.

### Fonctionnalités
-   Lecture d'un fichier texte (`data/inputs/input.txt`).
-   Nettoyage des données (minuscules, suppression de la ponctuation et des stop words).
-   Comptage des mots.
-   Export des résultats en CSV dans `data/outputs/wordcount_result.txt`.

### Prérequis
-   Docker et Docker Compose installés.

### Lancement avec Docker (Recommandé)

1.  Assurez-vous d'avoir un fichier d'entrée (par défaut `data/inputs/input.txt`).
2.  Lancez le conteneur :

```bash
cd spark-wordcount
docker-compose up --build
```

Le résultat sera généré dans `spark-wordcount/data/outputs/wordcount_result.txt`.

### Développement Local (Optionnel)
Si vous souhaitez exécuter le script sans Docker (nécessite `uv` et `Java 21` installés) :

```bash
cd spark-wordcount
uv sync
uv run spark-submit src/wordcount.py
```

## Auteurs
Projet réalisé par **Samuel RESSIOT** et **Yassine ZOUITNI** dans le cadre du M1 EPSI.
