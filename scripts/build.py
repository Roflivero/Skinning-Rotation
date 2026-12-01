"""Build the installable addon using an explicit public-file allowlist."""
import hashlib
import json
import re
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
FILES = ("SkinningRotation.toc", "SkinningValue.lua", "SkinningCorpses.lua",
         "SkinningHistory.lua", "SkinningOptions.lua", "SkinningRotation.lua", "README.md", "CHANGELOG.md", "LICENSE.txt")

def build():
    toc = (ROOT / "SkinningRotation.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)\s*$", toc, re.M).group(1)
    target = ROOT / "dist" / ("SkinningRotation-" + version + "-beta.zip")
    target.parent.mkdir(exist_ok=True)
    with ZipFile(target, "w", compression=ZIP_DEFLATED) as archive:
        for name in FILES:
            entry = ZipInfo("SkinningRotation/" + name, date_time=(2026, 1, 1, 0, 0, 0))
            entry.compress_type = ZIP_DEFLATED
            entry.external_attr = 0o644 << 16
            archive.writestr(entry, (ROOT / name).read_bytes())
    return target

if __name__ == "__main__":
    path = build()
    print(json.dumps({"file": str(path), "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}))
