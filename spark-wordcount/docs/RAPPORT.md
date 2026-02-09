# Rapport TP - WordCount avec PySpark et Docker

| | |
|---|---|
| **Projet** | POC WordCount - Apache Spark |
| **Module** | EPSI - Module Qualité des Données (M1) |
| **Version** | 1.0 |
| **Date** | 09 février 2026 |
| **Statut** | Validé - Tests concluants |
| **Auteurs** | Samuel RESSIOT, Yassine ZOUITNI |

---

## 1. Objectif

Realiser un pipeline de comptage de mots (WordCount) avec **Apache Spark** (via PySpark), execute dans un environnement **Docker** isole, avec gestion des dependances Python via **uv**.

Le WordCount est un exercice classique du Big Data qui consiste a compter les occurrences de chaque mot dans un texte, apres nettoyage et filtrage.

---

## 2. Structure du projet

```
spark-wordcount/
├── pyproject.toml          # Configuration du projet Python et dependances
├── Dockerfile              # Image Docker (Python + Java + Spark + uv)
├── docker-compose.yml      # Orchestration du conteneur
├── src/
│   └── wordcount.py        # Script PySpark principal
├── data/
│   ├── inputs/
│   │   └── input.txt       # Texte source a analyser
│   └── outputs/
│       └── wordcount_result.txt  # Resultats generes
```

---

## 3. Configuration et fichiers

### 3.1 Gestion des dependances — `pyproject.toml`

```toml
[project]
name = "spark-wordcount"
version = "0.1.0"
description = "POC Spark WordCount - TP Qualité de Données"
requires-python = ">=3.10"
dependencies = [
    "pyspark",
]
```

**Explication** : Ce fichier definit le projet Python au format standard (PEP 621). Il est utilise par **uv**, un gestionnaire de paquets Python moderne et rapide (alternative a pip/poetry). La seule dependance externe est `pyspark`, qui embarque le moteur Spark complet.

### 3.2 Script PySpark — `src/wordcount.py`

```python
import re
import os
import shutil
from pyspark import SparkContext

STOP_WORDS = {
    "le", "la", "les", "de", "des", "du", "un", "une", "et", "est", "en",
    "pour", "sont", "par", "avec", "qui", "que", "sur", "dans", "pas", "plus",
    "ou", "ce", "cette", "au", "aux", "se", "il", "elle", "nous", "vous",
    "ils", "elles", "son", "sa", "ses", "leur", "leurs",
    "l", "d", "n", "s", "c", "j", "qu",
}

OUTPUT_PATH = "data/outputs/wordcount_result.txt"


def clean_word(word):
    """Mise en minuscules et suppression de la ponctuation."""
    return re.sub(r"[^\w]", "", word.lower())


def main():
    sc = SparkContext("local[*]", "WordCount")
    sc.setLogLevel("WARN")

    lines = sc.textFile("data/inputs/input.txt")

    counts = (
        lines
        .flatMap(lambda line: line.split())
        .map(clean_word)
        .filter(lambda w: w != "" and w not in STOP_WORDS)
        .map(lambda w: (w, 1))
        .reduceByKey(lambda a, b: a + b)
        .sortBy(lambda x: x[1], ascending=False)
    )

    results = counts.collect()

    print("\n===== Résultats WordCount =====")
    for word, count in results:
        print(f"  {word}: {count}")
    print(f"===== {len(results)} mots uniques =====\n")

    # Sauvegarde en CSV simple
    if os.path.exists(OUTPUT_PATH):
        if os.path.isdir(OUTPUT_PATH):
            shutil.rmtree(OUTPUT_PATH)
        else:
            os.remove(OUTPUT_PATH)

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)

    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        f.write("mot,count\n")
        for word, count in results:
            f.write(f"{word},{count}\n")

    print(f"Résultats sauvegardés dans {OUTPUT_PATH}")

    sc.stop()


if __name__ == "__main__":
    main()
```

**Explication du pipeline de traitement** :

| Etape | Operation Spark | Description |
|-------|----------------|-------------|
| 1 | `sc.textFile()` | Lecture du fichier texte en RDD de lignes |
| 2 | `.flatMap(split)` | Decoupage de chaque ligne en mots individuels |
| 3 | `.map(clean_word)` | Mise en minuscules + suppression de la ponctuation via regex |
| 4 | `.filter()` | Suppression des chaines vides et des mots vides (stop words francaises) |
| 5 | `.map(w -> (w, 1))` | Transformation en paires cle-valeur `(mot, 1)` |
| 6 | `.reduceByKey(+)` | Agregation : somme des occurrences par mot |
| 7 | `.sortBy(desc)` | Tri par frequence decroissante |
| 8 | `.collect()` | Recuperation des resultats sur le driver |

Le `SparkContext` est configure en mode **local[\*]**, ce qui signifie que Spark utilise tous les coeurs CPU disponibles sur la machine pour le traitement parallele.

Les **stop words** sont des mots grammaticaux francais (articles, prepositions, pronoms, conjonctions) qui n'apportent pas de valeur semantique au comptage. Ils sont filtres pour ne garder que les mots significatifs.

### 3.3 Dockerfile

```dockerfile
FROM python:3.11-slim

# Installer Java (requis par Spark)
RUN apt-get update && \
    apt-get install -y --no-install-recommends openjdk-21-jre-headless && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64

# Installer uv
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

WORKDIR /app

# Copier les fichiers de config et installer les dépendances
COPY pyproject.toml .
RUN uv sync

# Copier le code source
COPY src/ src/

ENTRYPOINT ["uv", "run", "spark-submit", "src/wordcount.py"]
```

**Explication des etapes du build** :

1. **Image de base** : `python:3.11-slim` — image Python legere basee sur Debian
2. **Installation de Java** : OpenJDK 21 est requis car Spark est ecrit en Scala et s'execute sur la JVM
3. **Installation de uv** : copie du binaire depuis l'image officielle uv via un multi-stage `COPY --from`
4. **Installation des dependances** : `uv sync` lit le `pyproject.toml` et installe PySpark dans un environnement virtuel
5. **Copie du code source** : le script `wordcount.py` est copie dans l'image
6. **Point d'entree** : `uv run spark-submit` lance Spark avec le script Python

Le `COPY pyproject.toml` est fait **avant** le `COPY src/` pour profiter du cache Docker : tant que les dependances ne changent pas, l'etape `uv sync` est mise en cache et le rebuild est rapide.

### 3.4 Docker Compose — `docker-compose.yml`

```yaml
services:
  spark-wordcount:
    build: .
    volumes:
      - ./data:/app/data
```

**Explication** : Un seul service qui build l'image depuis le Dockerfile local. Le **volume** `./data:/app/data` monte le dossier `data/` de l'hote dans le conteneur, ce qui permet :
- Au conteneur de lire le fichier d'entree `data/inputs/input.txt`
- De persister le fichier de sortie `data/outputs/wordcount_result.txt` sur la machine hote apres l'execution

---

## 4. Execution

### 4.1 Commandes

```bash
# Build de l'image Docker
docker compose build

# Execution du WordCount
docker compose up
```

### 4.2 Sortie console

L'execution produit la sortie suivante :

```
===== Resultats WordCount =====
  spark: 12
  traitement: 4
  big: 4
  data: 4
  donnees: 3
  distribue: 3
  apache: 2
  permet: 2
  rdd: 2
  python: 2
  framework: 1
  traiter: 1
  wordcount: 1
  exemple: 1
  apprendre: 1
  distribuees: 1
  immuables: 1
  api: 1
  hadoop: 1
  utilises: 1
  ensemble: 1
  necessite: 1
  outils: 1
  comme: 1
  traite: 1
  applications: 1
  replication: 1
  essentiels: 1
  vraiment: 1
  genial: 1
  populaire: 1
  grandes: 1
  quantites: 1
  rapidement: 1
  classique: 1
  utilise: 1
  concept: 1
  collections: 1
  pyspark: 1
  souvent: 1
  etre: 1
  efficacement: 1
  docker: 1
  containeriser: 1
  langage: 1
===== 45 mots uniques =====

Resultats sauvegardes dans data/outputs/wordcount_result.txt
```

### 4.3 Fichier de sortie

Le fichier `data/outputs/wordcount_result.txt` est genere au format CSV :

```csv
mot,count
spark,12
traitement,4
big,4
data,4
donnees,3
distribue,3
apache,2
...
```

---

## 5. Analyse des resultats

- **45 mots uniques** identifies apres nettoyage et filtrage
- Le mot **"spark"** domine avec 12 occurrences, ce qui est coherent avec le sujet du texte
- Les termes techniques du Big Data (**traitement**, **big**, **data**, **distribue**, **rdd**) sont bien representes
- Les mots vides francais (le, la, de, est, etc.) ont ete correctement filtres
- Le pipeline de nettoyage (minuscules + suppression ponctuation) permet de regrouper correctement les variantes (ex: "Spark" et "spark" comptent ensemble)

---

## 6. Technologies utilisees

| Technologie | Role | Version |
|-------------|------|---------|
| **PySpark** | Framework de traitement distribue | 4.1.1 |
| **Python** | Langage du script | 3.11 |
| **Docker** | Conteneurisation de l'environnement | - |
| **Docker Compose** | Orchestration du conteneur | - |
| **uv** | Gestionnaire de dependances Python | latest |
| **OpenJDK** | Runtime Java requis par Spark | 21 |
