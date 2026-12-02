import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from urllib.parse import quote


FUNCTIONS = Path(__file__).resolve().parents[1] / "lib/configure-fedora-functions.sh"
JAPANESE = "ドキュメント"
ENCODED = quote(JAPANESE)


class UserPlacesTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.source = self.home / JAPANESE
        self.destination = self.home / "Documents"
        self.xbel = self.home / ".local/share/user-places.xbel"
        self.xbel.parent.mkdir(parents=True)
        self.xbel.write_text(f'<bookmark href="file:///{ENCODED}"/>\n')

    def modify(self, extra_env=None, japanese=JAPANESE, english="Documents", bookmark_optional=False):
        return subprocess.run(
            [
                "sh",
                "-c",
                '. "$1"; modify_user_places "$2" "$3" "$4"',
                "sh",
                str(FUNCTIONS),
                japanese,
                english,
                "true" if bookmark_optional else "",
            ],
            cwd=self.home,
            env={**os.environ, "HOME": str(self.home), **(extra_env or {})},
            capture_output=True,
            text=True,
        )

    def test_moves_all_contents_and_updates_bookmark(self):
        self.source.mkdir()
        self.destination.mkdir()
        (self.destination / "existing").write_text("keep")
        (self.source / "file").write_text("contents")
        (self.source / ".hidden").write_text("hidden")
        (self.source / "..hidden").write_text("also hidden")
        (self.source / "folder").mkdir()
        (self.source / "folder" / "nested").write_text("nested")
        (self.source / "link").symlink_to("missing")

        result = self.modify()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(self.source.exists())
        self.assertEqual((self.destination / "existing").read_text(), "keep")
        self.assertEqual((self.destination / "file").read_text(), "contents")
        self.assertEqual((self.destination / ".hidden").read_text(), "hidden")
        self.assertEqual((self.destination / "..hidden").read_text(), "also hidden")
        self.assertEqual((self.destination / "folder" / "nested").read_text(), "nested")
        self.assertTrue((self.destination / "link").is_symlink())
        self.assertIn("Documents", self.xbel.read_text())
        self.assertNotIn(ENCODED, self.xbel.read_text())

    def test_empty_source_is_removed(self):
        self.source.mkdir()
        result = self.modify()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(self.source.exists())
        self.assertTrue(self.destination.is_dir())

    def test_missing_source_still_updates_bookmark(self):
        result = self.modify()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Documents", self.xbel.read_text())
        self.assertFalse(self.destination.exists())

    def test_conflict_preserves_both_entries_after_bookmark_update(self):
        self.source.mkdir()
        self.destination.mkdir()
        (self.source / "file").write_text("source")
        (self.destination / "file").write_text("destination")
        result = self.modify()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.source / "file").read_text(), "source")
        self.assertEqual((self.destination / "file").read_text(), "destination")
        self.assertIn("Documents", self.xbel.read_text())
        self.assertNotIn(ENCODED, self.xbel.read_text())
        self.assertIn("already exists", (self.home / "log.txt").read_text())

    def test_missing_bookmark_prevents_migration(self):
        self.source.mkdir()
        (self.source / "file").write_text("contents")
        self.xbel.unlink()
        result = self.modify()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.source / "file").read_text(), "contents")
        self.assertFalse(self.destination.exists())

    def test_missing_bookmark_entry_prevents_migration(self):
        self.source.mkdir()
        (self.source / "file").write_text("contents")
        self.xbel.write_text("<xbel/>\n")
        result = self.modify()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.source / "file").read_text(), "contents")
        self.assertFalse(self.destination.exists())

    def test_optional_bookmark_allows_migration_without_shortcut(self):
        source = self.home / "テンプレート"
        destination = self.home / "Templates"
        source.mkdir()
        (source / "file").write_text("contents")
        self.xbel.write_text("<xbel/>\n")

        result = self.modify(japanese="テンプレート", english="Templates", bookmark_optional=True)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(source.exists())
        self.assertEqual((destination / "file").read_text(), "contents")
        self.assertIn("No Dolphin shortcut", (self.home / "log.txt").read_text())

    def test_optional_bookmark_allows_migration_without_user_places_file(self):
        source = self.home / "プロジェクト"
        destination = self.home / "Projects"
        source.mkdir()
        (source / "file").write_text("contents")
        self.xbel.unlink()

        result = self.modify(japanese="プロジェクト", english="Projects", bookmark_optional=True)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(source.exists())
        self.assertEqual((destination / "file").read_text(), "contents")

    def test_bookmark_write_failure_prevents_migration(self):
        self.source.mkdir()
        (self.source / "file").write_text("contents")
        bin_dir = self.home / "bin"
        bin_dir.mkdir()
        sed = bin_dir / "sed"
        sed.write_text("#!/bin/sh\nexit 1\n")
        sed.chmod(0o755)
        result = self.modify({"PATH": f"{bin_dir}:{os.environ['PATH']}"})
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.source / "file").read_text(), "contents")
        self.assertFalse(self.destination.exists())
        self.assertIn(ENCODED, self.xbel.read_text())

    def test_conflicting_directories_are_not_merged_or_replaced(self):
        (self.source / "folder").mkdir(parents=True)
        (self.destination / "folder").mkdir(parents=True)
        (self.source / "folder" / "file").write_text("source")
        result = self.modify()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.source / "folder" / "file").read_text(), "source")
        self.assertEqual(list((self.destination / "folder").iterdir()), [])

    def test_symlinked_source_is_not_migrated(self):
        other = self.home / "other"
        other.mkdir()
        (other / "file").write_text("contents")
        self.source.symlink_to(other, target_is_directory=True)
        result = self.modify()
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(self.source.is_symlink())
        self.assertEqual((other / "file").read_text(), "contents")
        self.assertIn("Documents", self.xbel.read_text())
        self.assertNotIn(ENCODED, self.xbel.read_text())


if __name__ == "__main__":
    unittest.main()
