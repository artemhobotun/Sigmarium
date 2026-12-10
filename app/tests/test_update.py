import importlib.machinery
import importlib.util
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


UPDATE = Path(__file__).resolve().parents[2] / "bin/update"
loader = importlib.machinery.SourceFileLoader("pulse_update", str(UPDATE))
updater = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(updater)


def make_plist(path, version):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(plistlib.dumps({
        "CFBundleIdentifier": updater.BUNDLE_ID,
        "CFBundleShortVersionString": version,
    }))


class UpdateTests(unittest.TestCase):
    def test_git_failure_uses_the_same_commit_from_github_archive(self):
        commit = "a" * 40
        with tempfile.TemporaryDirectory() as directory:
            stage = Path(directory)

            def run(*args, **_):
                if args[0] == "/usr/bin/git":
                    raise subprocess.CalledProcessError(128, args)
                if args[0] == "/usr/bin/tar":
                    make_plist(Path(args[4]) / "app/Sigmarium/Info.plist", "0.5.1")
                if args[0] == "/bin/bash":
                    make_plist(Path(args[-1]) / "Contents/Info.plist", "0.5.1")

            with patch.object(updater, "run", side_effect=run) as command:
                updater.prepare("v0.5.1", commit, stage)
            self.assertTrue(any(call.args[-1] == updater.ARCHIVE + commit for call in command.call_args_list))
            self.assertEqual(updater.bundle_version(stage / "New Sigmarium.app"), "0.5.1")

    @unittest.skipUnless(sys.platform == "darwin", "Atomic bundle exchange uses macOS renamex_np")
    def test_launch_failure_restores_the_installed_bundle(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stage = root / "stage"
            app = root / "Sigmarium.app"
            candidate = stage / "New Sigmarium.app"
            make_plist(app / "Contents/Info.plist", "0.5.0")
            make_plist(candidate / "Contents/Info.plist", "0.5.1")

            def run(*args):
                if args[0] == "/usr/bin/open":
                    self.assertEqual(updater.bundle_version(app), "0.5.1")
                    raise subprocess.CalledProcessError(1, args)

            with patch.object(updater.Path, "home", return_value=root), patch.object(updater, "wait_for_exit"), \
                    patch.object(updater, "run", side_effect=run):
                with self.assertRaises(subprocess.CalledProcessError):
                    updater.install(app, stage, 123, "0.5.0", "0.5.1")
            self.assertEqual(updater.bundle_version(app), "0.5.0")
            self.assertEqual(updater.bundle_version(candidate), "0.5.1")
