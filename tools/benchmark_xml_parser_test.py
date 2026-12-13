import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

import benchmark_xml_parser as bench


class ParserVariantTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name in bench.PARSER_FILES:
            path = self.root / name
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(name.encode())
        self.sources = bench.ParserSources(self.root)
        self.comparison = bench.Comparison.__new__(bench.Comparison)
        self.comparison.args = SimpleNamespace(merged_ref=bench.MERGED)

    def variant(self, readers):
        def load(ref, name):
            self.assertEqual(ref, bench.MERGED)
            return b"historical " + name.encode()

        with patch.object(self.comparison, "historical_file", side_effect=load), \
                patch.object(bench, "read", return_value="\n".join(readers)):
            return self.comparison.merged_sources(self.sources.original)

    def test_inline_reader_does_not_compile_split_files_and_restores_after_failure(self):
        with self.assertRaisesRegex(RuntimeError, "compile failed"):
            with self.sources.variant(self.variant([])) as manifest:
                for name in bench.READER_FILES:
                    self.assertIsNone(manifest[name])
                    self.assertFalse((self.root / name).exists())
                raise RuntimeError("compile failed")
        for name in bench.PARSER_FILES:
            self.assertEqual((self.root / name).read_bytes(), name.encode())

    def test_split_readers_come_from_the_same_revision_as_the_parser(self):
        with self.sources.variant(self.variant(bench.READER_FILES)):
            for name in ("xmlcompat/parser.v", *bench.READER_FILES):
                self.assertEqual((self.root / name).read_bytes(), b"historical " + name.encode())


if __name__ == "__main__":
    unittest.main()
