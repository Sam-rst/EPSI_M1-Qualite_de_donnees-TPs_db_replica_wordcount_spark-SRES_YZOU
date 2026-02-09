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
