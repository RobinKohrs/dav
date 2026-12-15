"""Regression tests: isolated homes, no GUI, no network, no real project writes."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock


HELPERS = Path(__file__).resolve().parents[1]
SCRIPT = HELPERS / "project_management/dav_project_registry.py"
MANAGER = SCRIPT.with_name("dav_project_manager.sh")
NEWSTORY = SCRIPT.with_name("newstory")
RMSTORY = SCRIPT.with_name("rmstory")
NOTESTORY = SCRIPT.with_name("notestory")
spec = importlib.util.spec_from_file_location("registry", SCRIPT)
registry = importlib.util.module_from_spec(spec)
spec.loader.exec_module(registry)
crs_spec = importlib.util.spec_from_file_location("story_crs", SCRIPT.with_name("dav_story_crs.py"))
story_crs = importlib.util.module_from_spec(crs_spec)
crs_spec.loader.exec_module(story_crs)


class RegistryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name).resolve()
        self.root = self.home / "projects"
        self.root.mkdir()
        self.config = self.home / ".config/dav/projects.json"
        self.env = dict(os.environ, HOME=str(self.home), PROJECTS_CONFIG_FILE=str(self.config),
                        PROJECTS_BASE_DIR=str(self.root), NEWSTORY_BASE=str(self.root),
                        NEWSTORY_VAULT=str(self.home / "vault"), NEWSTORY_EU_VAULT=str(self.home / "eu"),
                        NEWSTORY_RAYCAST_DIR=str(self.home / "raycast"), NEWSTORY_NO_OPEN="1")
        self.env.pop("NEWSTORY_NO_REGISTER", None)

    def project(self, name="dst/2026/08/2026-08-lobau", marker="lobau.Rproj"):
        folder = self.root / name
        folder.mkdir(parents=True, exist_ok=True)
        if marker:
            file = folder / marker
            file.parent.mkdir(parents=True, exist_ok=True)
            file.touch()
        return folder

    def run_cli(self, *args, ok=True):
        result = subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env,
                                text=True, capture_output=True)
        if ok:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout)
        return result

    def rows(self):
        return json.loads(self.config.read_text())["projects"]

    def test_discovers_lobau_notes_old_layout_and_nested_personal(self):
        expected = [self.project(), self.project("ndr/2026/2026-04-notes", None),
                    self.project("personal/r/example", ".git")]
        self.run_cli("refresh")
        self.assertEqual({p["path"] for p in self.rows()}, {str(p) for p in expected})
        self.assertEqual(self.run_cli("get", "lobau", "--field", "path").stdout.strip(), str(expected[0]))

    def test_does_not_register_data_children_or_dependencies(self):
        parent = self.project()
        self.project("dst/2026/08/2026-08-lobau/data/false", "wrong.Rproj")
        self.project("personal/node_modules/false", ".git")
        self.project("personal/.hidden", "wrong.Rproj")
        self.run_cli("refresh")
        self.assertEqual([p["path"] for p in self.rows()], [str(parent)])

    def test_qgz_in_qgis_subfolder_and_no_hidden_empty_rproj(self):
        folder = self.project("personal/map", "qgis/map.qgz")
        (folder / ".Rproj").touch()
        self.run_cli("refresh")
        row = self.rows()[0]
        self.assertEqual(row["r_proj_file"], "")
        self.assertEqual(row["qgs_file"], str(folder / "qgis/map.qgz"))

    def test_duplicate_names_get_distinct_labels_and_paths(self):
        first = self.project("dst/2026/08/2026-08-lobau")
        second = self.project("ndr/2026/08/2026-08-lobau")
        self.run_cli("refresh")
        self.assertEqual(len({p["name"] for p in self.rows()}), 2)
        self.assertEqual({p["path"] for p in self.rows()}, {str(first), str(second)})
        self.run_cli("get", "lob", ok=False)

    def test_repeat_add_and_refresh_are_idempotent(self):
        folder = self.project()
        self.run_cli("add", "Lobau custom title", str(folder))
        self.run_cli("add", "Another title", str(folder))
        self.run_cli("refresh")
        before = self.config.stat().st_mtime_ns
        self.run_cli("refresh")
        self.assertEqual(before, self.config.stat().st_mtime_ns)
        self.assertEqual(self.rows()[0]["name"], "Lobau custom title")
        self.assertEqual(len(self.rows()), 1)

    def test_corrupt_registry_is_never_reset(self):
        folder = self.project()
        self.config.parent.mkdir(parents=True)
        for content in ('{"projects":', '{"projects": "wrong"}', '{"projects": [{"name": "x", "path": 2}]}'):
            self.config.write_text(content)
            for args in [("refresh",), ("add", "lobau", str(folder)), ("remove", "lobau")]:
                self.run_cli(*args, ok=False)
                self.assertEqual(self.config.read_text(), content)

    def test_dry_run_is_read_only(self):
        self.project()
        result = self.run_cli("refresh", "--dry-run")
        self.assertEqual(json.loads(result.stdout)["total"], 1)
        self.assertFalse(self.config.parent.exists())

    def test_missing_scan_root_does_not_create_registry(self):
        self.run_cli("refresh", str(self.home / "missing"), ok=False)
        self.assertFalse(self.config.exists())

    def test_missing_projects_preserved_and_diagnosed(self):
        folder = self.project()
        self.run_cli("add", "lobau", str(folder))
        (folder / "lobau.Rproj").unlink()
        folder.rmdir()
        self.run_cli("refresh")
        self.assertEqual(len(self.rows()), 1)
        self.assertIn("Missing directory", self.run_cli("check", ok=False).stdout)
        self.run_cli("get", "lobau", ok=False)

    def test_metadata_and_backup_preserved(self):
        folder = self.project()
        self.run_cli("add", "lobau", str(folder))
        config = json.loads(self.config.read_text())
        config["custom"] = {"keep": True}
        config["projects"][0]["preferred_app"] = "rstudio"
        self.config.write_text(json.dumps(config))
        before = self.config.read_bytes()
        self.run_cli("refresh")
        self.assertEqual(self.config.with_suffix(".json.bak").read_bytes(), before)
        self.assertEqual(json.loads(self.config.read_text())["custom"], {"keep": True})
        self.assertEqual(self.rows()[0]["preferred_app"], "rstudio")

    def test_failed_replace_leaves_original_intact(self):
        self.run_cli("refresh")
        original = self.config.read_bytes()
        with mock.patch.object(registry.os, "replace", side_effect=OSError("test failure")):
            with self.assertRaises(OSError):
                registry.atomic_write(self.config, b"bad")
        self.assertEqual(self.config.read_bytes(), original)
        self.assertEqual(list(self.config.parent.glob(".projects.json.*")), [])

    def test_concurrent_adds_do_not_lose_updates(self):
        processes = []
        for i in range(12):
            folder = self.project(f"personal/project-{i}", ".git")
            processes.append(subprocess.Popen([sys.executable, str(SCRIPT), "add", f"project-{i}", str(folder)],
                                              env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE))
        for process in processes:
            _, stderr = process.communicate(timeout=20)
            self.assertEqual(process.returncode, 0, stderr)
        self.assertEqual(len(self.rows()), 12)

    def test_quotes_spaces_unicode_and_shell_characters_are_data(self):
        folder = self.project("personal/Grüne 'Städte' $(touch BAD)", "map.qgz")
        self.run_cli("add", 'Grüne "Städte" $HOME', str(folder))
        self.assertEqual(self.rows()[0]["path"], str(folder))
        self.run_cli("get", "Grüne", "--field", "path")
        self.assertFalse((self.home / "BAD").exists())

    def test_symlink_loops_are_not_followed(self):
        folder = self.project()
        (self.root / "loop").symlink_to(self.root)
        (self.root / "alias").symlink_to(folder)
        self.run_cli("refresh")
        self.assertEqual(len(self.rows()), 1)

    def test_stale_project_file_is_rediscovered(self):
        folder = self.project()
        self.run_cli("add", "lobau", str(folder))
        (folder / "lobau.Rproj").rename(folder / "renamed.Rproj")
        result = self.run_cli("get", "lobau", "--field", "r_proj_file")
        self.assertEqual(result.stdout.strip(), str(folder / "renamed.Rproj"))

    def test_bash_and_zsh_source_without_writes_and_refresh(self):
        self.project()
        for shell in ("/bin/bash", "/bin/zsh"):
            result = subprocess.run([shell, "-c", 'set -u; source "$1"', "test", str(MANAGER)],
                                    env=self.env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(self.config.parent.exists())
        for shell in ("/bin/bash", "/bin/zsh"):
            result = subprocess.run([shell, "-c", 'source "$1"; dav_projects refresh; dav_projects open lobau cd; pwd',
                                     "test", str(MANAGER)], env=self.env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertTrue(result.stdout.strip().endswith("2026-08-lobau"), result.stdout)

    def test_newstory_direct_and_raycast_symlink_register(self):
        link = self.home / "newstory.sh"
        link.symlink_to(NEWSTORY)
        for script, title in ((NEWSTORY, "Direct test"), (link, "Grüne Städte")):
            result = subprocess.run(["/bin/bash", str(script), "personal", title], env=self.env,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual({p["name"] for p in self.rows()}, {"Direct test", "Grüne Städte"})
        for row in self.rows():
            self.assertTrue((Path(row["path"]) / "unterlagen/pdfs").is_dir())
            links = Path(row["path"]) / "unterlagen/links"
            self.assertTrue(links.is_dir() and not links.is_symlink())
        self.assertTrue(all(p["r_proj_file"].endswith(".Rproj") for p in self.rows()))
        self.assertTrue(all(p["qgs_file"].endswith(".qgs") for p in self.rows()))
        qgs = Path(self.rows()[0]["qgs_file"]).read_text(encoding="utf-8")
        self.assertIn('version="3.44.12-Solothurn"', qgs)

    def test_notestory_writes_raycast_command_for_existing_story(self):
        folder = self.root / "dst/2026/08/2026-08-lobau/analysis"
        folder.mkdir(parents=True)
        (self.home / "eu/work").mkdir(parents=True)
        notes = self.home / "eu/work/dst/01_Projekte/2026-08-lobau"
        notes.mkdir(parents=True)
        (notes / "Readme.md").write_text("# bleibt\n", encoding="utf-8")
        result = subprocess.run(["/bin/bash", str(NOTESTORY)], cwd=folder, env=self.env,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        script = self.home / "raycast/notes-dst-lobau.sh"
        self.assertIn("notes dst lobau", script.read_text(encoding="utf-8"))
        self.assertIn("vault=eu", script.read_text(encoding="utf-8"))
        self.assertEqual((notes / "Readme.md").read_text(encoding="utf-8"), "# bleibt\n")

    def test_newstory_keeps_the_notes_in_the_project(self):
        (self.home / "eu/work").mkdir(parents=True)
        env = dict(self.env, NEWSTORY_NO_ARTICLE="1")
        created = subprocess.run(["/bin/bash", str(NEWSTORY), "dst", "Waffen"], env=env,
                                 capture_output=True, text=True)
        self.assertEqual(created.returncode, 0, created.stderr)
        folder = Path(self.rows()[0]["path"])
        readme = (folder / "README.md").read_text(encoding="utf-8")
        for heading in ("## Frage", "## Daten", "## Quellen und Links", "## Gesprächspartner", "## Notizen"):
            self.assertIn(heading, readme)
        self.assertIn(f"`work/dst/01_Projekte/{folder.name}/links/`", readme)
        self.assertIn("Read README.md first", (folder / "AGENTS.md").read_text(encoding="utf-8"))
        eu = self.home / "eu/work/dst/01_Projekte" / folder.name
        self.assertEqual(sorted(p.name for p in eu.iterdir()), ["links"])
        self.assertTrue((folder / "unterlagen/pdfs").is_dir())
        self.assertTrue((folder / "unterlagen/links").is_symlink())
        self.assertEqual((folder / "unterlagen/links").resolve(), (eu / "links").resolve())
        self.assertFalse((self.home / "vault/stories").exists())
        self.assertFalse((self.home / "raycast").exists())

    def test_newstory_sets_the_crs_of_its_countries(self):
        for outlet, land, crs in (("dst", "", 31287), ("ndr", "", 25832), ("dst", "at de", 3035),
                                  ("personal", "us,at", 8857)):
            env = dict(self.env, NEWSTORY_LAND=land)
            result = subprocess.run(["/bin/bash", str(NEWSTORY), outlet, f"Karte {crs}"], env=env,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.rows()), 4)
        for row in self.rows():
            crs = row["name"].split()[-1]
            qgs = Path(row["qgs_file"]).read_text(encoding="utf-8")
            project_crs = qgs.split("<projectCrs>")[1].split("</projectCrs>")[0]
            self.assertIn(f"<authid>EPSG:{crs}</authid>", project_crs)
            self.assertIn(f'ID["EPSG",{crs}]', project_crs)
            folder = Path(row["path"])
            self.assertRegex((folder / "README.md").read_text(encoding="utf-8"), rf"- EPSG:{crs} .*, im QGIS-Projekt")
            self.assertIn(f"Transform geodata to EPSG:{crs} ", (folder / "AGENTS.md").read_text(encoding="utf-8"))

    def test_newstory_with_unknown_country_creates_nothing(self):
        env = dict(self.env, NEWSTORY_LAND="atlantis")
        result = subprocess.run(["/bin/bash", str(NEWSTORY), "dst", "Karte"], env=env,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn("Unbekanntes Land: atlantis", result.stderr)
        self.assertEqual(list(self.root.iterdir()), [])
        self.assertFalse(self.config.exists())

    def test_crs_choice_by_countries(self):
        self.assertEqual(story_crs.pick(["at"]), [31287, 25833, 3035])
        self.assertEqual(story_crs.pick(["at", "de"]), [3035, 31287, 25832])
        self.assertEqual(story_crs.pick(["us", "at"]), [8857, 5070, 31287, 3035])
        self.assertEqual(story_crs.pick(["il"]), [2039, 32636])
        self.assertEqual(story_crs.pick(["32637", "at"]), [32637, 31287, 25833, 3035])
        stored = json.loads(story_crs.DATA.read_text(encoding="utf-8"))
        offered = {code for _, _, codes in story_crs.COUNTRIES for code in codes}
        self.assertEqual({int(code) for code in stored}, offered)

    def test_rmstory_removes_every_story_artifact(self):
        (self.home / "eu/work").mkdir(parents=True)
        env = dict(self.env, NEWSTORY_NO_ARTICLE="1", RMSTORY_TRASH_DIR=str(self.home / "trash"))
        created = subprocess.run(["/bin/bash", str(NEWSTORY), "dst", "Waffen"], env=env,
                                 capture_output=True, text=True)
        self.assertEqual(created.returncode, 0, created.stderr)
        folder = self.rows()[0]["path"]
        # What newstory made for stories before 2026-10-13
        older = [self.home / "vault/stories" / f"{Path(folder).name}.md", self.home / "raycast/notes-dst-waffen.sh"]
        for file in older:
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text("alt\n", encoding="utf-8")
        leftovers = [folder, self.home / "eu/work/dst/01_Projekte" / Path(folder).name, *older]
        self.assertTrue(all(Path(p).exists() for p in leftovers))
        removed = subprocess.run(["/bin/bash", str(RMSTORY), "--yes", "Waffen"], env=env,
                                 capture_output=True, text=True)
        self.assertEqual(removed.returncode, 0, removed.stderr)
        self.assertFalse(any(Path(p).exists() for p in leftovers))
        self.assertEqual(self.rows(), [])
        self.assertEqual(len(list((self.home / "trash").iterdir())), 4)

    def test_rmstory_refuses_base_and_unregistered_folders(self):
        (self.root / "personal/random").mkdir(parents=True)
        for target in (self.root, self.root / "personal/random"):
            result = subprocess.run(["/bin/bash", str(RMSTORY), "--yes", str(target)], env=self.env,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 1, result.stdout)
            self.assertTrue(target.exists())

    def test_scanner_compatibility_entry_point(self):
        self.project()
        result = subprocess.run(["/bin/bash", str(SCRIPT.with_name("dav_scan_projects.sh")), str(self.root)],
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.rows()), 1)


if __name__ == "__main__":
    unittest.main()
