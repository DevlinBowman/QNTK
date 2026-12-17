"""Bound coverage history within each build, keeping finished reports available across failed attempts."""

from contextlib import contextmanager
import fcntl
from pathlib import Path
import shutil
import tempfile

REPORT_LIMIT = 2
MARKER = ".strata-coverage"


def previous_runs(build, current):
    for path in build.glob("run-*"):
        if path == current or path.is_symlink() or not path.is_dir():
            continue
        marker = path / MARKER
        if marker.is_file() and not marker.is_symlink():
            yield path


def expired_runs(build, current):
    # summary.txt is the last file written by report(). Comparing runs can
    # change directory timestamps, so order reports by the summary itself.
    completed = []
    for path in previous_runs(build, current):
        summary = path / "summary.txt"
        if summary.is_file():
            completed.append((summary.stat().st_mtime_ns, path))
        else:
            yield path
    available = REPORT_LIMIT - int((current / "summary.txt").is_file())
    for _, path in sorted(completed, reverse=True)[available:]:
        yield path


@contextmanager
def coverage_run(build):
    build.mkdir(exist_ok=True, parents=True)
    # The suite shares one CMake build. Serialize compilation and cleanup so
    # another invocation cannot remove an active run or rebuild its library.
    with (build / ".coverage.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        directory = Path(tempfile.mkdtemp(prefix="run-", dir=build))
        (directory / MARKER).touch()
        try:
            yield directory
        finally:
            for path in expired_runs(build, directory):
                shutil.rmtree(path)
