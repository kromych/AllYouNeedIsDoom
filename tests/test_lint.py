"""Check that CI lints the source files used by both game backends."""
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import lint


class LintTests(unittest.TestCase):
    def test_frontends_check_both_backends(self):
        for lang in ('hare', 'modula2', 'c3'):
            with self.subTest(lang=lang), patch('lint.run') as run:
                lint.lint_port(lang, 'badc', 'zig')
                folder = lint.SRC / lang
                inputs = [call.args[-1] for call in run.call_args_list]
                self.assertCountEqual(inputs, folder.rglob('*' + lint.EXTENSIONS[lang]))
                self.assertTrue(any(path.parent.name == 'desktop' for path in inputs))
                self.assertTrue(any(path.parent.name == 'headless' for path in inputs))
                for call in run.call_args_list:
                    self.assertIn('-fsyntax-only', call.args)
                    self.assertIn('-Werror', call.args)
                    if lang == 'modula2':
                        self.assertIn(call.args[-1].with_suffix('.def'), call.args)

    def test_clippy_denies_warnings_on_each_backend(self):
        with patch('lint.run') as run:
            lint.lint_port('rust', 'badc', 'zig')
        checks = [c.args for c in run.call_args_list if 'clippy' in c.args]
        self.assertCountEqual(['desktop' in args for args in checks], [False, True])
        for args in checks:
            self.assertEqual(args[-3:], ('--', '-D', 'warnings'))

    def test_zig_checks_without_reformatting(self):
        with patch('lint.run') as run:
            lint.lint_port('zig', 'badc', 'zig')
        run.assert_called_once_with('zig', 'fmt', '--check', '--ast-check', lint.SRC / 'zig')

    def test_c_users_of_the_playground_header_need_its_directory(self):
        for header in (None, Path('include')):
            with patch('lint.run') as run, patch('raylib.source', return_value=Path('raylib')):
                lint.lint_c(header)
            names = {str(a) for a in run.call_args.args if str(a).endswith('.c')}
            self.assertIn(str(lint.PLATFORM / 'heap.c'), names)
            for path in (lint.PLATFORM / 'playground.c', lint.ROOT / 'tests/playground.c'):
                self.assertEqual(header is not None, str(path) in names)

    def test_workflow_lints_every_language_and_the_harness(self):
        ci = (lint.ROOT / '.github/workflows/ci.yml').read_text()
        self.assertIn('python tools/lint.py --lang ${{ matrix.language }}', ci)
        for tool in ['ruff check tools tests', 'actionlint', 'tools/lint.py --lang c']:
            self.assertIn(tool, ci)
        self.assertIn('-config-file .github/actionlint.yaml .github/workflows/*.yml', ci)
