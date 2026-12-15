import contextlib
import io
import tempfile
import unittest
from pathlib import Path

from sync_skills import sync


class SkillSyncTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="sakana-skill-test-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.shared = self.root / ".agents" / "skills"
        self.local = self.root / "local"
        self.dest = self.root / ".sakana" / "skills"
        self.shared.mkdir(parents=True)

    def skill(self, path, text):
        path.mkdir(parents=True, exist_ok=True)
        (path / "SKILL.md").write_text(text, encoding="utf-8")
        return path

    def sync(self):
        with contextlib.redirect_stdout(io.StringIO()):
            sync(self.shared, self.local, self.dest)

    def test_materializes_external_mansk_link_and_supporting_files(self):
        source = self.skill(self.root / "cache" / "delegate", "delegate")
        (source / "refs").mkdir()
        (source / "refs" / "brief.md").write_text("brief", encoding="utf-8")
        (source / "outside").symlink_to(self.root / "not-copied")
        (self.shared / "delegate").symlink_to(source)
        self.sync()
        target = self.dest / "delegate"
        self.assertFalse(target.is_symlink())
        self.assertEqual((target / "SKILL.md").read_text(), "delegate")
        self.assertEqual((target / "refs" / "brief.md").read_text(), "brief")
        self.assertTrue((target / "outside").is_symlink())

    def test_update_prune_and_leave_unmanaged_paths_alone(self):
        self.skill(self.shared / "checkpoint", "shared")
        self.skill(self.local / "checkpoint", "local")
        stale = self.skill(self.local / "stale", "old")
        self.skill(self.local / "manual", "repo copy")
        self.skill(self.dest / "manual", "my copy")
        (self.dest / "linked").symlink_to(self.root / "missing")
        self.skill(self.local / "linked", "should not replace the link")
        self.sync()
        self.assertEqual((self.dest / "checkpoint" / "SKILL.md").read_text(), "local")

        (stale / "SKILL.md").unlink()
        self.skill(self.local / "checkpoint", "updated")
        self.sync()
        self.assertEqual((self.dest / "checkpoint" / "SKILL.md").read_text(), "updated")
        self.assertFalse((self.dest / "stale").exists())
        self.assertEqual((self.dest / "manual" / "SKILL.md").read_text(), "my copy")
        self.assertTrue((self.dest / "linked").is_symlink())

    def test_refuses_to_write_into_a_symlinked_destination(self):
        outside = self.root / "other-directory"
        outside.mkdir()
        self.dest.parent.mkdir()
        self.dest.symlink_to(outside)
        with self.assertRaisesRegex(ValueError, "must not be a symlink"):
            self.sync()
        self.assertEqual(list(outside.iterdir()), [])
