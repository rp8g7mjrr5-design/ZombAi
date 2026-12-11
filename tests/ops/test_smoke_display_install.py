"""The client smoke job's display install must survive a runner's broken extra package
source (PR #613, 2026-12-11: packages.microsoft.com answered 403 and the job failed before
any test ran). Runs the real script against a fake sudo and apt-get on PATH.
"""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / ".github/scripts/install_smoke_display.sh"
CI = (REPO / ".github/workflows/ci.yml").read_text()


def run(update_rc: int, install_fails: int):
    """install_fails: how many install calls fail before one succeeds (99 = always)."""
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        (d / "sudo").write_text('#!/bin/sh\nexec "$@"\n')
        (d / "apt-get").write_text(f"""#!/bin/sh
echo "$1" >> "{d}/calls"
if [ "$1" = update ]; then exit {update_rc}; fi
n=$(grep -c install "{d}/calls")
[ "$n" -gt {install_fails} ] && exit 0 || exit 100
""")
        for f in ("sudo", "apt-get"):
            (d / f).chmod(0o755)
        env = dict(os.environ, PATH=f"{d}:{os.environ['PATH']}", APT_TRIES="3", APT_WAIT="0")
        p = subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True, timeout=30)
        calls = (d / "calls").read_text().split()
        return p.returncode, calls, p.stdout


class SmokeDisplayInstallTest(unittest.TestCase):
    def test_ci_uses_the_script(self):
        self.assertIn("bash .github/scripts/install_smoke_display.sh", CI)
        self.assertNotIn("sudo apt-get update -qq && sudo apt-get install", CI)

    def test_a_broken_extra_source_does_not_fail_the_job(self):
        rc, calls, out = run(update_rc=100, install_fails=0)
        self.assertEqual(rc, 0, out)
        self.assertEqual(calls, ["update", "install"])
        self.assertIn("::warning::", out)

    def test_a_clean_update_installs_once(self):
        rc, calls, _ = run(update_rc=0, install_fails=0)
        self.assertEqual((rc, calls), (0, ["update", "install"]))

    def test_a_mirror_hiccup_is_retried(self):
        rc, calls, _ = run(update_rc=0, install_fails=1)
        self.assertEqual((rc, calls.count("install")), (0, 2))

    def test_an_install_that_never_works_still_fails(self):
        rc, calls, out = run(update_rc=0, install_fails=99)
        self.assertEqual(rc, 1)
        self.assertEqual(calls.count("install"), 3)
        self.assertIn("::error::", out)


if __name__ == "__main__":
    unittest.main()
