"""Exercise the runner's history policy in disposable builds without compiling Strata."""

import os
from pathlib import Path
import tempfile
import unittest

from retention import coverage_run


class CoverageHistory(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.build = Path(temp.name) / "core"

    def completed(self, timestamp):
        with coverage_run(self.build) as path:
            summary = path / "summary.txt"
            summary.write_text("finished")
            os.utime(summary, (timestamp, timestamp))
        return path

    def test_baseline_is_readable_until_comparison_finishes(self):
        oldest = self.completed(1)
        previous = self.completed(2)
        (oldest / "notes.txt").touch()
        with coverage_run(self.build) as current:
            (current / "summary.txt").write_text("finished")
            self.assertTrue(oldest.exists())
        self.assertEqual(set(self.build.glob("run-*")), {previous, current})

    def test_failures_keep_both_reports_and_only_the_latest_partial(self):
        first = self.completed(1)
        second = self.completed(2)
        for _ in range(2):
            with self.assertRaises(InterruptedError), coverage_run(self.build) as partial:
                raise InterruptedError()
        self.assertEqual(set(self.build.glob("run-*")), {first, second, partial})
        third = self.completed(3)
        self.assertEqual(set(self.build.glob("run-*")), {second, third})

    def test_cleanup_leaves_other_suites_unmanaged_folders_and_links_alone(self):
        with coverage_run(self.build.parent / "consumers") as other:
            (other / "summary.txt").touch()
        unmanaged = self.build / "run-personal"
        unmanaged.mkdir(parents=True)
        link = self.build / "run-link"
        link.symlink_to(other, target_is_directory=True)
        for timestamp in range(1, 4):
            self.completed(timestamp)
        self.assertTrue(unmanaged.is_dir())
        self.assertTrue(link.is_symlink())
        self.assertTrue(other.is_dir())


if __name__ == "__main__":
    unittest.main()
