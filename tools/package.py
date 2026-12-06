#!/usr/bin/env python3
"""Build the installable Forever Compass ZIP and its SHA-256 checksum."""

from __future__ import annotations

import argparse
import hashlib
import re
import sys
from pathlib import Path, PurePosixPath
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ADDON = "ForeverCompass"
ROOT = Path(__file__).resolve().parents[1]
VERSION = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9]+(?:[.-][A-Za-z0-9]+)*)?")


def build(output_dir: Path, tag: str | None) -> Path:
    addon = ROOT / ADDON
    if output_dir == addon or addon in output_dir.parents:
        raise ValueError(f"Output directory must be outside {ADDON}.")
    toc = addon / f"{ADDON}.toc"
    lines = toc.read_text(encoding="utf-8-sig").splitlines()
    versions = [line.partition(":")[2].strip() for line in lines if line.startswith("## Version:")]
    if len(versions) != 1 or not VERSION.fullmatch(versions[0]):
        raise ValueError(f"{toc.name} needs a single numeric version, optionally with a prerelease suffix.")
    version = versions[0]
    if tag is not None and tag != f"v{version}":
        raise ValueError(f"Tag {tag!r} does not match TOC version {version!r}.")

    files = []
    for path in sorted(addon.rglob("*")):
        if path.is_symlink():
            raise ValueError(f"Unexpected symlink in add-on: {path.relative_to(ROOT)}")
        if path.is_file():
            files.append(path.relative_to(addon).as_posix())
    entries = set(files)
    load_order = [line.strip() for line in lines if line.strip() and not line.lstrip().startswith("#")]
    if not load_order:
        raise ValueError(f"{toc.name} lists no add-on files.")
    for line in load_order:
        entry = PurePosixPath(line.replace("\\", "/"))
        if entry.as_posix() not in entries:
            raise ValueError(f"{toc.name} lists a missing or invalid file: {line}")

    output_dir.mkdir(parents=True, exist_ok=True)
    package = output_dir / f"{ADDON}-v{version}.zip"
    with ZipFile(package, "w") as archive:
        for entry in files:
            archive.writestr(
                ZipInfo(f"{ADDON}/{entry}"), (addon / entry).read_bytes(), compress_type=ZIP_DEFLATED
            )
    with ZipFile(package) as archive:
        bad_file = archive.testzip()
        if bad_file:
            raise ValueError(f"ZIP verification failed at {bad_file}.")
    digest = hashlib.sha256(package.read_bytes()).hexdigest()
    package.with_suffix(".zip.sha256").write_text(f"{digest}  {package.name}\n", encoding="ascii")
    return package


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag", help="Require a tag matching the version in the TOC.")
    parser.add_argument("--output-dir", type=Path, default=ROOT / "dist")
    args = parser.parse_args()
    try:
        package = build(args.output_dir.resolve(), args.tag)
    except (OSError, ValueError) as error:
        print(f"Packaging failed: {error}", file=sys.stderr)
        return 1
    print(package)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
