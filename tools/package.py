"""Builds dist/Sideline-<version>.zip with the files listed in Sideline.toc."""
import os
import re
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    toc_path = os.path.join(ROOT, "Sideline.toc")
    with open(toc_path, encoding="utf-8") as f:
        toc = f.read()
    version = re.search(r"^## Version:\s*(\S+)", toc, re.M).group(1)
    files = ["Sideline.toc", "LICENSE", "README.md", "CHANGELOG.md"]
    files += [l.strip() for l in toc.splitlines() if l.strip() and not l.startswith("#")]
    os.makedirs(os.path.join(ROOT, "dist"), exist_ok=True)
    out = os.path.join(ROOT, "dist", f"Sideline-{version}.zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name in files:
            z.write(os.path.join(ROOT, name), f"Sideline/{name}")
    print(out)


if __name__ == "__main__":
    main()
