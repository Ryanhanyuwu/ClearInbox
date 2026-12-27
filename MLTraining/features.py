"""Language-neutral ASCII byte contract shared with SMSFeatures.swift."""
import re

WIDTH = 8192
LIMIT = 2048


def normalized(text):
    return re.sub(rb"[^a-z0-9]+", b" ", text.encode()[:LIMIT].lower()).strip()


def template(text):
    return re.sub(rb"[0-9]+", b"0", normalized(text))


def bucket(feature):
    value = 2166136261
    for byte in feature:
        value = ((value ^ byte) * 16777619) & 0xffffffff
    return value % (WIDTH - 4)


def indices(text):
    raw = text.encode()[:LIMIT].lower()
    clean = template(text)
    words = clean.split()
    result = {bucket(b"w" + word) for word in words}
    result.update(bucket(b"b" + a + b" " + b) for a, b in zip(words, words[1:]))
    for n in (3, 4):
        result.update(bucket(b"c" + clean[i:i+n]) for i in range(len(clean)-n+1))
    for i, pattern in enumerate((b"http://", b"https://", b"www.", b".com")):
        if pattern in raw:
            result.add(WIDTH - 4 + i)
    return sorted(result)
