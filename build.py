"""Build the offline dictionary and installation ZIP with Python 3.8+."""
import hashlib
import sqlite3
import re
from collections import defaultdict
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent
src = root / "sources"
plugin = root / "wubi86.koplugin"
data = (src / "wubi86.dict.yaml").read_bytes()
assert hashlib.sha256(data).hexdigest() == "f833d86b72341fe82e069a425b6625f29ef85f1bc0f34f6fb7975fe514888b5a"
entries = []
for line in data.decode().split("\n...\n", 1)[1].splitlines():
    fields = line.split("\t")
    if len(fields) < 3 or not re.fullmatch("[a-y]{1,4}", fields[1]) or line.startswith("#"):
        continue
    word, code, score = fields[:3]
    assert word and not re.search(r"\s", word)
    if re.search(r"[\U00020000-\U0003ffff]", word):
        continue
    entries.append((int(score or 0), code, word))

exact = defaultdict(list)
extra = defaultdict(list)
for _, code, word in sorted(entries, key=lambda x: -x[0]):
    exact[code].append(word)
    for i in range(1, len(code)):
        if len(extra[code[:i]]) < 12:
            extra[code[:i]].append(word)
    # A noninitial Z substitutes for one unknown root.
    for i in range(1, len(code)):
        exact[code[:i] + 'z' + code[i+1:]].append(word)

db = plugin / "wubi.sqlite3"
tmp = db.with_suffix(".tmp")
tmp.unlink(missing_ok=True)
con = sqlite3.connect(tmp)
con.execute("CREATE TABLE codes(code TEXT PRIMARY KEY, words TEXT, hints TEXT) WITHOUT ROWID")
con.executemany("INSERT INTO codes VALUES(?,?,?)",
    ((c, " ".join(dict.fromkeys(exact[c])), " ".join(extra[c])) for c in sorted(exact.keys() | extra.keys())))
con.commit()
assert con.execute("pragma integrity_check").fetchone()[0] == "ok"
assert con.execute("SELECT words FROM codes WHERE code='wqiy'").fetchone()[0] == "你 仰泳"
assert "䟧" in exact["khlg"]
for c, w in [('khlg','中国'), ('wqvb','你好'), ('kwwl','中华人民共和国'), ('wqiy','你')]:
    assert con.execute("SELECT words FROM codes WHERE code=?", (c,)).fetchone()[0].split()[0] == w
con.close()
tmp.replace(db)
print(len(entries), "entries,", db.stat().st_size, "bytes")
with ZipFile(root / "Wubi86-KOReader.zip", "w", ZIP_DEFLATED) as z:
    for f in [*sorted(plugin.glob("*.lua")), db, root / "README.md", src / "AUTHORS", src / "LICENSE"]:
        z.write(f, f"{plugin.name}/{f.name}")
