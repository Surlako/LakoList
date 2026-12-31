"""Build a reproducible installation archive from the TOC and documentation."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import re

root = Path(__file__).resolve().parents[1]
addon = root / "LakoList"
toc = (addon / "LakoList.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$", toc, re.M)[1]
assets = ["Icons.tga", "Icons-LICENSE.txt", "LiberationSans-Regular.ttf",
          "LiberationSans-Bold.ttf", "Fonts-LICENSE.txt"]
files = ["LakoList.toc", "README.txt", *assets] + [s.strip() for s in toc.splitlines() if s.endswith(".lua")]
assert len(files) == len(set(files))
assert set(files) == {p.name for p in addon.iterdir() if p.is_file()}
assert all(Path(name).name == name and not (addon / name).is_symlink() for name in files)
atlas = (addon / "Icons.tga").read_bytes()
assert len(atlas) == 18 + 128*128*4 and atlas[2] == 2 and atlas[12:18] == bytes([128,0,128,0,32,8])
for glyph in range(11):
    x, y = glyph % 4 * 32, glyph // 4 * 32
    assert any(atlas[21+4*((127-y-j)*128+x+i)] for j in range(32) for i in range(32)), glyph
for asset in assets:
    data = (addon / asset).read_bytes()
    if asset.endswith(".ttf"):
        assert data[:4] == bytes([0,1,0,0]) and len(data) > 100000
    if asset.endswith(".txt"):
        assert "Copyright" in data.decode()
out = root / "dist" / f"LakoList-v{version}-forever.zip"
out.parent.mkdir(exist_ok=True)
with ZipFile(out, "w") as archive:
    for name in sorted(files):
        meta = ZipInfo(f"LakoList/{name}", date_time=(2026, 12, 29, 0, 0, 0))
        meta.external_attr = 0o100644 << 16
        meta.create_system = 3
        archive.writestr(meta, (addon / name).read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
with ZipFile(out) as archive:
    assert archive.testzip() is None
    for name in files:
        assert archive.read(f"LakoList/{name}") == (addon / name).read_bytes()
print(f"Verified {out.name} with {len(files)} files")
