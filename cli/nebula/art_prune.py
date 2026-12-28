import os
import sys
import time

from nebula.art import CACHE

LIMIT_MB = 150


def prune(folder=CACHE, limit=LIMIT_MB * 1024 * 1024):
    files = []
    now = time.time()
    try:
        entries = list(os.scandir(folder))
    except FileNotFoundError:
        return 0, 0
    for e in entries:
        try:
            if not e.is_file(follow_symlinks=False):
                continue
            st = e.stat(follow_symlinks=False)
        except FileNotFoundError:
            continue
        if e.name.endswith(".part") and now - st.st_mtime < 3600:
            continue
        files.append((st.st_mtime, st.st_size, e.path))
    total = sum(f[1] for f in files)
    removed = freed = 0
    for _, size, path in sorted(files):
        if total - freed <= limit:
            break
        try:
            os.remove(path)
        except FileNotFoundError:
            pass
        except OSError:
            continue
        removed += 1
        freed += size
    return removed, freed


def main():
    limit = int(sys.argv[1]) if len(sys.argv) > 1 else LIMIT_MB
    removed, freed = prune(limit=limit * 1024 * 1024)
    print(f"removed {removed} covers, freed {freed / 1048576:.0f} MB")


if __name__ == "__main__":
    main()
