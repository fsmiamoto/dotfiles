#!/usr/bin/env python3
"""Materialize Sakana skills without replacing user-managed directories."""

import shutil
from pathlib import Path
from tempfile import TemporaryDirectory


MARKER = ".dotfiles-skill"
OWNER = "dotfiles: sakana/sync_skills.py\n"


def skills_at(root: Path) -> dict[str, Path]:
    if not root.is_dir():
        return {}
    return {
        entry.name: entry
        for entry in root.iterdir()
        if not entry.name.startswith(".") and (entry / "SKILL.md").is_file()
    }


def managed(path: Path) -> bool:
    if path.is_symlink() or not path.is_dir():
        return False
    marker = path / MARKER
    return not marker.is_symlink() and marker.is_file() and marker.read_bytes() == OWNER.encode()


def sync(shared: Path, local: Path, dest: Path) -> None:
    # Keep the actual skill trees inside a WASI-readable directory. Just
    # relinking the mansk symlinks would still point outside the preopen.
    if dest.is_symlink() or dest.parent.is_symlink():
        raise ValueError(f"Sakana skill destination must not be a symlink: {dest}")
    sources = skills_at(shared) | skills_at(local)
    dest.mkdir(mode=0o700, parents=True, exist_ok=True)

    with TemporaryDirectory(prefix=".skill-sync-", dir=dest.parent) as scratch:
        stage = Path(scratch) / "new"
        old = Path(scratch) / "old"
        for name, source in sorted(sources.items()):
            target = dest / name
            exists = target.exists() or target.is_symlink()
            if exists and not managed(target):
                print(f"Kept unmanaged skill: {target}")
                continue

            shutil.copytree(source, stage, symlinks=True, ignore=shutil.ignore_patterns(MARKER, ".git"))
            (stage / MARKER).write_text(OWNER, encoding="utf-8")
            if exists:
                target.rename(old)
            try:
                stage.rename(target)
            except OSError:
                if exists:
                    old.rename(target)
                raise
            if exists:
                shutil.rmtree(old)
            print(f"Synced {name}")

    for target in sorted(dest.iterdir()):
        if target.name not in sources and managed(target):
            shutil.rmtree(target)
            print(f"Removed stale managed skill: {target.name}")


if __name__ == "__main__":
    home = Path.home()
    # The current skill loader resolves this path from HOME, not SAKANA_HOME.
    sync(home / ".agents" / "skills", Path(__file__).resolve().parent / "skills", home / ".sakana" / "skills")
