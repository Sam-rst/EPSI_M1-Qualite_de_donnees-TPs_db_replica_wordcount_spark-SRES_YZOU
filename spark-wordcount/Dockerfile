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
