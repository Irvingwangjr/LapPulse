"""Exercise the real state wrappers and receipt pushes against a throwaway bare Git remote."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class GrowthStateTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.env = {
            "PATH": os.environ["PATH"],
            "HOME": tmp.name,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_ALLOW_PROTOCOL": "file",
            "GITHUB_SERVER_URL": self.root.as_uri(),
            "GITHUB_REPOSITORY": "sample",
            "GITHUB_TOKEN": "canary-for-tests",
            "PYTHONDONTWRITEBYTECODE": "1",
            "PYTHON": sys.executable,
        }
        subprocess.run(["git", "init", "--quiet", "--bare", "sample.git"], cwd=tmp.name,
                       env=self.env, check=True)

    def step(self, job, script, expect_failure=False):
        directory = self.root / job
        directory.mkdir(exist_ok=True)
        proc = subprocess.run(["bash", "-c", "source marketing/state.sh\n" + script],
                              cwd=ROOT, env={**self.env, "RUNNER_TEMP": str(directory)},
                              text=True, capture_output=True, timeout=25)
        self.assertEqual(proc.returncode != 0, expect_failure, proc.stderr)
        return directory / "state"

    def test_receipt_push_then_metrics_and_new_runner(self):
        first = self.step("publish", """growth_open
          "$PYTHON" -c 'import sys; sys.path.insert(0, "marketing"); import publish, os
from pathlib import Path
publish.persist(Path(os.environ["GROWTH_STATE_DIR"]), {"sha256": "a"*64, "status": "pending"}, first=True)'
        """)
        second = self.step("analytics", "growth_open")
        receipt = Path("receipts") / ("a" * 64 + ".json")
        self.assertEqual((first / receipt).read_bytes(), (second / receipt).read_bytes())
        metrics = Path("marketing/analytics/abc123_-qwe.json")
        report = Path("marketing/LEARNINGS.md")
        (second / metrics).parent.mkdir(parents=True)
        (second / metrics).write_text("{}")
        (second / report).write_text("Results")
        (second / "scratch").write_text(self.env["GITHUB_TOKEN"])
        self.step("analytics", "growth_save_analytics")
        third = self.step("fresh", """growth_open
          before=$(growth_git rev-parse HEAD)
          growth_save_analytics
          test "$before" = "$(growth_git rev-parse HEAD)"
        """)
        self.assertEqual((third / metrics).read_text(), "{}")
        self.assertEqual((third / report).read_text(), "Results")
        self.assertFalse((third / "scratch").exists())
        for folder in (first, second, third):
            self.assertNotIn(self.env["GITHUB_TOKEN"], (folder / ".git/config").read_text())

    def test_reject_symlink_before_checkout(self):
        self.step("untrusted", """growth_open
          mkdir "$GROWTH_STATE_DIR/marketing"
          ln -s /dev/null "$GROWTH_STATE_DIR/marketing/LEARNINGS.md"
          growth_git add -- marketing/LEARNINGS.md
          growth_git commit -qm 'test fixture'
          growth_git push origin HEAD:refs/heads/growth-data
        """)
        checkout = self.step("fresh", "growth_open", expect_failure=True)
        self.assertFalse((checkout / "marketing").exists())

    def test_transport_failure_is_not_an_empty_history(self):
        self.step("network", 'GITHUB_REPOSITORY=missing; growth_open', expect_failure=True)
