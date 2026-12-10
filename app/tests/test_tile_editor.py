from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


@unittest.skipUnless(sys.platform == "darwin", "The tile editor is a macOS SwiftUI app")
class TileEditorTests(unittest.TestCase):
    def test_drag_preferences_and_account_identity(self):
        source = Path(__file__).resolve().parent.parent / "Sigmarium"
        compiler = source.parents[1] / "bin" / "lib" / "swiftc-macos"
        test = Path(__file__).with_name("TileEditorTests.swift")
        with tempfile.TemporaryDirectory() as directory:
            executable = str(Path(directory) / "tile-editor-tests")
            subprocess.run([
                "/bin/bash", str(compiler),
                str(source / "CardLayout.swift"), str(source / "PulseStore.swift"),
                str(source / "TileEditor.swift"), str(source / "TileBadge.swift"),
                str(source / "QuotaHealth.swift"),
                str(source / "PulseAppearance.swift"),
                str(test), "-o", executable,
            ], check=True)
            subprocess.run([executable], check=True)
