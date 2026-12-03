"""Builds assets/pronunciation/cmudict.txt.gz from the CMU Pronouncing
Dictionary (https://github.com/cmusphinx/cmudict, BSD licence).

Keeps the first (most common) pronunciation of each word, one per line:
`word<TAB>PHONES` with ARPAbet phones and their stress digits.

Usage: python3 tool/build_pronunciation_asset.py path/to/cmudict.dict
"""

import gzip
import re
import sys

source, target = sys.argv[1], "assets/pronunciation/cmudict.txt.gz"
lines = []
with open(source, encoding="utf-8") as f:
    for line in f:
        line = line.split("#", 1)[0].strip()  # drop trailing comments
        if not line:
            continue
        word, phones = line.split(" ", 1)
        if re.search(r"\(\d+\)$", word):  # alternative pronunciation
            continue
        lines.append(f"{word}\t{phones}")

# mtime=0: the same input always gives the same bytes.
with gzip.GzipFile(target, "wb", compresslevel=9, mtime=0) as out:
    out.write("\n".join(lines).encode("utf-8"))
print(f"{len(lines)} words -> {target}")
