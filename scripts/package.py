"""Build a reproducible installation archive from the TOC and documentation."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import re

root = Path(__file__).resolve().parents[1]
addon = root / "LakoList"
toc = (addon / "LakoList.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$", toc, re.M)[1]
files = ["LakoList.toc", "README.txt"] + [s.strip() for s in toc.splitlines() if s.endswith(".lua")]
assert len(files) == len(set(files))
assert set(files) == {p.name for p in addon.iterdir() if p.is_file()}
assert all(Path(name).name == name and not (addon / name).is_symlink() for name in files)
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
