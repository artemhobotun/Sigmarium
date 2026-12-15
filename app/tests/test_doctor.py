"""The upgrade report in issue #1: a broken claude link and a missing agy gave a bare "No data"."""
import io
import os
from pathlib import Path
import runpy
import sys
from contextlib import redirect_stdout
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "bin/lib"))
import doctor  # noqa: E402

DATA = runpy.run_path(str(ROOT / "bin/sigmarium-data"))
CHECK = runpy.run_path(str(ROOT / "bin/check"))


def executable(path, text="#!/bin/sh\necho 1.5.31\n"):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(0o755)
    return path


class DoctorTests(unittest.TestCase):
    def setUp(self):
        self.folder = TemporaryDirectory()
        self.home = Path(self.folder.name)
        self.bin = self.home / ".local/bin"
        self.bin.mkdir(parents=True)
        path = patch.dict(os.environ, {"PATH": str(self.home / "empty")})
        path.start()
        self.addCleanup(path.stop)
        system = patch.object(doctor, "EXTRA_PATH", ())
        system.start()
        self.addCleanup(system.stop)
        self.addCleanup(self.folder.cleanup)

    def test_broken_claude_link_is_named_without_the_home_folder(self):
        (self.bin / "claude").symlink_to(self.home / "versions/2.0.1/claude")
        reason = doctor.claude_cli(self.home)
        self.assertEqual(reason, "~/.local/bin/claude points to a Claude Code version that no longer exists")
        self.assertNotIn(str(self.home), reason)

    def test_working_claude_is_fine(self):
        target = executable(self.home / "versions/2.1.0/claude")
        (self.bin / "claude").symlink_to(target)
        self.assertIsNone(doctor.claude_cli(self.home))

    def test_missing_claude(self):
        self.assertEqual(doctor.claude_cli(self.home), "the claude command was not found")

    def test_agy_missing_old_and_current(self):
        self.assertEqual(doctor.antigravity_cli(self.home), "Antigravity CLI (agy) was not found")
        executable(self.bin / "agy")
        self.assertIsNone(doctor.antigravity_cli(self.home, version=lambda cli: (1, 5, 31)))
        self.assertEqual(doctor.antigravity_cli(self.home, version=lambda cli: (1, 4, 9)),
                         "Antigravity CLI 1.4.9 is older than 1.5.22")
        self.assertEqual(doctor.agy_version(str(self.bin / "agy")), (1, 5, 31))


class CardIssueTests(unittest.TestCase):
    def test_offline_antigravity_row_names_the_cli(self):
        offline = {"provider": "antigravity", "source": "offline",
                   "usage": {"updatedAt": "2026-01-10T18:00:00+00:00"},
                   "diagnostic": {"message": "Update agy to v1.5.22 or later to read Antigravity quota"}}
        card, = DATA["provider_cards"]("antigravity", [offline])
        self.assertEqual(card["issue"], "antigravity-cli")
        self.assertEqual(card["windows"], [])

    def test_claude_without_fetch_strategy_names_the_cli(self):
        failed = {"provider": "claude", "error": {"message": "No available fetch strategy for claude"}}
        card, = DATA["provider_cards"]("claude", [failed])
        self.assertEqual(card["issue"], "claude-cli")

    def test_local_tool_check_replaces_no_data_only_without_measurements(self):
        empty = DATA["provider_cards"]("claude", [{"provider": "claude", "error": {"message": "re-grant access"}}])
        explained = DATA["explain"]("claude", empty, checks={"claude": lambda: "broken"})
        self.assertEqual(explained[0]["issue"], "claude-cli")
        healthy = DATA["provider_cards"]("claude", [{"provider": "claude", "usage": {
            "updatedAt": "2026-01-10T18:00:00+00:00", "primary": {"usedPercent": 10, "windowMinutes": 300}}}])
        self.assertNotIn("issue", DATA["explain"]("claude", healthy, checks={"claude": lambda: "broken"})[0])


class CheckAdviceTests(unittest.TestCase):
    def test_advice_names_the_fix(self):
        with patch.dict(CHECK["TOOL_CHECKS"], claude=lambda: "the claude command was not found"):
            text = CHECK["advice"]("claude", [{"issue": "claude-cli"}])
        self.assertIn("the claude command was not found", text)
        self.assertIn("Reinstall Claude Code", text)
        with patch.dict(CHECK["TOOL_CHECKS"], antigravity=lambda: None):
            self.assertIn("Refresh", CHECK["advice"]("claude", [{"issue": "authorization"}]))
            self.assertEqual(CHECK["advice"]("antigravity", [{}]), CHECK["GENERIC"])

    def test_environment_prints_one_note_per_problem(self):
        out = io.StringIO()
        with patch.dict(CHECK["TOOL_CHECKS"], claude=lambda: None,
                        antigravity=lambda: "Antigravity CLI (agy) was not found"), redirect_stdout(out):
            self.assertEqual(CHECK["environment"](["claude", "antigravity"]), 1)
        self.assertTrue(out.getvalue().startswith("NOTE antigravity: "))



class BuildTests(unittest.TestCase):
    def test_build_bundles_every_local_module_the_collector_imports(self):
        collector = (ROOT / "bin/sigmarium-data").read_text()
        build = (ROOT / "bin/build").read_text()
        local = {path.stem for path in (ROOT / "bin/lib").glob("*.py")}
        imported = {name for name in local if f"import {name}" in collector}
        self.assertIn("doctor", imported)
        for name in imported:
            self.assertIn(f"bin/lib/{name}.py", build, f"bin/build does not bundle {name}.py")


if __name__ == "__main__":
    unittest.main()
