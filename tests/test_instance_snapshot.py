"""Tests for the instance snapshot written for each model version."""

import json
import os
import shutil
import tempfile
import unittest
from unittest import mock

from pipeline.utils import (
    INSTANCE_SNAPSHOT_FOLDER,
    InstanceLoader,
    _find_all_instances,
    save_instance_snapshot,
)

VERSION = "v9.0"
COMMIT = "0123456789abcdef0123456789abcdef01234567"


class InstanceSnapshotTest(unittest.TestCase):

    def setUp(self):
        self.root = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)

        # The loader and the build resolve their folders against the working directory.
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(self.root)

        _find_all_instances.cache_clear()
        self.addCleanup(_find_all_instances.cache_clear)

        self.instances_root = os.path.join(
            self.root, "_sources", "openMINDS_instances", "instances", VERSION
        )
        self.loader = InstanceLoader()
        patcher = mock.patch.object(InstanceLoader, "get_commit", return_value=COMMIT)
        patcher.start()
        self.addCleanup(patcher.stop)

    def write_instance(self, *path_parts, identifier):
        path = os.path.join(self.instances_root, *path_parts)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as instance_file:
            json.dump({"@id": identifier, "@type": "https://example.org/types/Thing"}, instance_file)

    def read_snapshot_file(self, *path_parts):
        path = os.path.join(self.root, "target", VERSION, INSTANCE_SNAPSHOT_FOLDER, *path_parts)
        with open(path, "r", encoding="utf-8") as snapshot_file:
            return json.load(snapshot_file)

    def test_each_instance_folder_becomes_one_file_sorted_by_id(self):
        self.write_instance("terminologies", "species", "rattus.jsonld", identifier="x/b/rattus")
        self.write_instance("terminologies", "species", "mus.jsonld", identifier="x/b/mus")
        self.write_instance("licenses", "ccBy.jsonld", identifier="x/a/ccBy")

        save_instance_snapshot(VERSION, self.loader)

        species = self.read_snapshot_file("terminologies", "species.json")
        self.assertEqual([document["@id"] for document in species], ["x/b/mus", "x/b/rattus"])
        licenses = self.read_snapshot_file("licenses.json")
        self.assertEqual([document["@id"] for document in licenses], ["x/a/ccBy"])

    def test_the_snapshot_holds_every_instance_file(self):
        self.write_instance("terminologies", "species", "mus.jsonld", identifier="x/mus")
        self.write_instance("atlases", "atlasA", "region.jsonld", identifier="x/region")
        self.write_instance("atlases", "atlasB", "region.jsonld", identifier="y/regionB")

        save_instance_snapshot(VERSION, self.loader)

        identifiers = []
        snapshot_root = os.path.join(self.root, "target", VERSION, INSTANCE_SNAPSHOT_FOLDER)
        for folder, _, file_names in os.walk(snapshot_root):
            for file_name in file_names:
                if file_name == "snapshot.json":
                    continue
                with open(os.path.join(folder, file_name), "r", encoding="utf-8") as snapshot_file:
                    identifiers.extend(document["@id"] for document in json.load(snapshot_file))
        self.assertEqual(sorted(identifiers), ["x/mus", "x/region", "y/regionB"])

    def test_the_snapshot_records_the_commit_it_was_read_from(self):
        self.write_instance("licenses", "ccBy.jsonld", identifier="x/ccBy")

        save_instance_snapshot(VERSION, self.loader)

        record = self.read_snapshot_file("snapshot.json")
        self.assertEqual(record["commit"], COMMIT)
        self.assertEqual(
            record["repository"], "https://github.com/openMetadataInitiative/openMINDS_instances")

    def test_the_index_lists_each_file_with_its_type_and_instance_names(self):
        self.write_instance("terminologies", "species", "rattus.jsonld",
                            identifier="https://example.org/instances/species/rattus")
        self.write_instance("terminologies", "species", "mus.jsonld",
                            identifier="https://example.org/instances/species/mus")
        self.write_instance("licenses", "ccBy.jsonld",
                            identifier="https://example.org/instances/licenses/ccBy")

        save_instance_snapshot(VERSION, self.loader)

        self.assertEqual(self.read_snapshot_file("snapshot.json")["files"], [
            {"instances": ["ccBy"], "iriPrefix": "https://example.org/instances/licenses/",
             "path": "licenses.json", "type": "https://example.org/types/Thing"},
            {"instances": ["mus", "rattus"], "iriPrefix": "https://example.org/instances/species/",
             "path": "terminologies/species.json", "type": "https://example.org/types/Thing"},
        ])

    def test_a_folder_with_two_identifier_prefixes_is_an_error(self):
        self.write_instance("licenses", "ccBy.jsonld", identifier="x/ccBy")
        self.write_instance("licenses", "mit.jsonld", identifier="y/mit")

        with self.assertRaises(ValueError):
            save_instance_snapshot(VERSION, self.loader)

    def test_a_folder_with_two_types_is_an_error(self):
        self.write_instance("licenses", "ccBy.jsonld", identifier="x/ccBy")
        path = os.path.join(self.instances_root, "licenses", "other.jsonld")
        with open(path, "w", encoding="utf-8") as instance_file:
            json.dump({"@id": "x/other", "@type": "https://example.org/types/Other"}, instance_file)

        with self.assertRaises(ValueError):
            save_instance_snapshot(VERSION, self.loader)

    def test_a_version_without_instances_gets_no_snapshot(self):
        save_instance_snapshot(VERSION, self.loader)

        self.assertFalse(os.path.exists(os.path.join(self.root, "target", VERSION)))

    def test_the_files_are_indented_with_sorted_keys(self):
        path = os.path.join(self.instances_root, "licenses", "ccBy.jsonld")
        os.makedirs(os.path.dirname(path))
        with open(path, "w", encoding="utf-8") as instance_file:
            json.dump({"name": "CC BY", "@type": "T", "@id": "x/ccBy"}, instance_file)

        save_instance_snapshot(VERSION, self.loader)

        snapshot_path = os.path.join(self.root, "target", VERSION, INSTANCE_SNAPSHOT_FOLDER, "licenses.json")
        with open(snapshot_path, "r", encoding="utf-8") as snapshot_file:
            text = snapshot_file.read()
        self.assertEqual(
            text, '[\n  {\n    "@id": "x/ccBy",\n    "@type": "T",\n    "name": "CC BY"\n  }\n]\n')


if __name__ == "__main__":
    unittest.main()
