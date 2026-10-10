import re

FORBIDDEN_TERMS = [
    "hisse",
    "borsa",
    "bist",
    "fon",
    "altın",
    "gümüş",
    "kripto",
    "bitcoin",
    "dolar",
    "euro",
    "döviz",
    "tahvil",
    "bono",
    "eurobond",
    "bes",
    "gayrimenkul",
    "emlak",
    "kaldıraç",
    "forex",
]


def _fold(text: str) -> str:
    folded = text.replace("İ", "i").replace("I", "i").lower()
    return folded.translate(str.maketrans("ışğüöç", "isguoc"))


def find_forbidden(text: str) -> list[str]:
    """Return forbidden terms that appear as whole words."""
    folded = _fold(text)
    hits: list[str] = []
    for term in FORBIDDEN_TERMS:
        needle = _fold(term)
        if re.search(rf"(?<!\w){re.escape(needle)}(?!\w)", folded):
            hits.append(term)
    return hits

