"""tool/deps/build.py の依存の向きの検査（classify / check）のテスト。

lakos は呼ばず、lakos の JSON 出力と同じ形の小さなデータで確かめる。
実行: python3 -m unittest discover -s tool/deps
"""

import contextlib
import importlib.util
import io
import unittest
from pathlib import Path
from unittest import mock

# `import build` だと、pip の build パッケージやリポジトリの build/ とぶつかるので、パスで読み込む
_spec = importlib.util.spec_from_file_location(
    "deps_build", Path(__file__).with_name("build.py")
)
build = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(build)


def graph(*pairs, extra_nodes=(), acyclic=True):
    """(from, to) の組から、lakos の JSON と同じ形のデータを作る。"""
    names = {n for pair in pairs for n in pair} | set(extra_nodes)
    return {
        "nodes": {f"/lib/{n}.dart": {"label": n} for n in names},
        "edges": [
            {"from": f"/lib/{a}.dart", "to": f"/lib/{b}.dart", "directive": "import"}
            for a, b in pairs
        ],
        "metrics": {
            "isAcyclic": acyclic,
            "firstCycle": [] if acyclic else ["/lib/a.dart", "/lib/b.dart"],
            "numNodes": len(names),
        },
    }


def kinds(data):
    _, _, edges, violations, unassigned = build.classify(data)
    return {(a, b): k for a, b, k in edges}, violations, unassigned


class ClassifyTest(unittest.TestCase):
    def test_upper_to_lower_layer_is_fine(self):
        edges, violations, _ = kinds(graph(("home_page", "daily_repository")))
        self.assertEqual(edges, {("home_page", "daily_repository"): "down"})
        self.assertEqual(violations, [])

    def test_skipping_layers_is_fine(self):
        # 入口 -> 純粋ロジック（2 層飛ばし）
        edges, violations, _ = kinds(graph(("main", "judge")))
        self.assertEqual(edges, {("main", "judge"): "down"})
        self.assertEqual(violations, [])

    def test_lower_to_upper_layer_is_a_violation(self):
        edges, violations, _ = kinds(graph(("judge", "home_page")))
        self.assertEqual(violations, [("judge", "home_page")])
        self.assertEqual(edges, {("judge", "home_page"): "violation"})

    def test_adjacent_layer_upward_is_a_violation(self):
        # 保存の層（1）から画面の層（2）
        _, violations, _ = kinds(graph(("daily_repository", "daily_page")))
        self.assertEqual(violations, [("daily_repository", "daily_page")])

    def test_same_layer_is_not_a_violation(self):
        edges, violations, _ = kinds(graph(("daily_banner", "daily_page")))
        self.assertEqual(edges, {("daily_banner", "daily_page"): "same"})
        self.assertEqual(violations, [])

    def test_using_a_shared_part_is_fine_from_any_layer(self):
        pairs = [(a, "language") for a in ("main", "daily_page", "daily_stats", "judge")]
        edges, violations, _ = kinds(graph(*pairs))
        self.assertEqual(violations, [])
        self.assertEqual(edges, {})  # 共通部品への依存は図にも出さない

    def test_only_the_entry_layer_may_read_app_dependencies(self):
        # AppDependencies は組み立てる側。入口（main / home_page）だけが読み、画面・部品は引数で受け取る
        _, violations, _ = kinds(
            graph(("main", "app_dependencies"), ("home_page", "app_dependencies"))
        )
        self.assertEqual(violations, [])
        for screen in ("calculator_form", "daily_page", "daily_banner", "app_drawer"):
            _, violations, _ = kinds(graph((screen, "app_dependencies")))
            self.assertEqual(violations, [(screen, "app_dependencies")], screen)

    def test_app_dependencies_may_use_the_lower_layers(self):
        _, violations, _ = kinds(
            graph(
                ("app_dependencies", "daily_repository"),
                ("app_dependencies", "calculator"),
                ("app_dependencies", "share"),
            )
        )
        self.assertEqual(violations, [])

    def test_shared_part_importing_another_file_is_a_violation(self):
        _, violations, _ = kinds(graph(("share", "judge")))
        self.assertEqual(violations, [("share", "judge")])

    def test_shared_part_importing_another_shared_part_is_fine(self):
        _, violations, _ = kinds(graph(("share", "links")))
        self.assertEqual(violations, [])

    def test_unassigned_file_is_reported_and_not_a_violation(self):
        edges, violations, unassigned = kinds(
            graph(("new_file", "judge"), ("main", "new_file"))
        )
        self.assertEqual(unassigned, ["new_file"])
        self.assertEqual(violations, [])
        self.assertEqual(edges, {})

    def test_test_files_are_ignored(self):
        data = graph(("judge", "judge_isolate"))
        data["nodes"]["/test/judge_test.dart"] = {"label": "judge_test"}
        data["edges"].append(
            {"from": "/test/judge_test.dart", "to": "/lib/judge.dart", "directive": "import"}
        )
        _, violations, unassigned = kinds(data)
        self.assertEqual(violations, [])
        self.assertEqual(unassigned, [])

    def test_every_file_is_in_exactly_one_group(self):
        members = [m for _, _, ms in build.LAYERS for m in ms] + build.SHARED
        self.assertEqual(len(members), len(set(members)))


def folder_graph(*pairs):
    """("folder/name", "folder/name") の組から、フォルダ付きの lakos の JSON を作る。"""
    ids = {n for pair in pairs for n in pair}
    return {
        "nodes": {f"/lib/{n}.dart": {"label": n.split("/")[-1]} for n in ids},
        "edges": [
            {"from": f"/lib/{a}.dart", "to": f"/lib/{b}.dart", "directive": "import"}
            for a, b in pairs
        ],
        "metrics": {"isAcyclic": True, "firstCycle": [], "numNodes": len(ids)},
    }


class FolderCyclesTest(unittest.TestCase):
    def test_folder_of(self):
        self.assertEqual(build.folder_of("/lib/calculator/judge.dart"), "calculator")
        self.assertIsNone(build.folder_of("/lib/main.dart"))
        self.assertIsNone(build.folder_of("/test/judge_test.dart"))

    def test_one_way_dependencies_are_fine(self):
        data = folder_graph(
            ("history/history_page", "calculator/result_text"),
            ("calculator/result_text", "format/number_style"),
            ("history/history_page", "format/number_style"),
        )
        self.assertEqual(build.folder_cycles(data), [])

    def test_imports_inside_a_folder_are_not_a_cycle(self):
        data = folder_graph(
            ("calculator/calculator_form", "calculator/calculator_controller"),
        )
        self.assertEqual(build.folder_cycles(data), [])

    def test_mutual_folders_are_reported_with_their_imports(self):
        data = folder_graph(
            ("calculator/calculator_controller", "history/history_entry"),
            ("history/history_entry", "calculator/factorization"),
            ("history/history_page", "format/number_style"),
        )
        self.assertEqual(
            build.folder_cycles(data),
            [
                (
                    ["calculator", "history"],
                    [
                        ("calculator_controller", "history_entry"),
                        ("history_entry", "factorization"),
                    ],
                )
            ],
        )

    def test_a_longer_cycle_is_one_group(self):
        data = folder_graph(
            ("a/x", "b/y"),
            ("b/y", "c/z"),
            ("c/z", "a/w"),
            ("c/z", "d/v"),
        )
        groups = [g for g, _ in build.folder_cycles(data)]
        self.assertEqual(groups, [["a", "b", "c"]])

    def test_files_directly_under_lib_are_ignored(self):
        data = folder_graph(("main", "app/home_page"), ("app/home_page", "main"))
        self.assertEqual(build.folder_cycles(data), [])


def pubspec_dependencies(path):
    """pubspec.yaml の dependencies のパッケージ名（dev_dependencies は含まない）。"""
    deps, inside = set(), False
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if not line.startswith(" "):
            inside = line.rstrip() == "dependencies:"
        elif inside and line.startswith("  ") and not line.startswith("   "):
            deps.add(line.strip().split(":")[0])
    return deps


def levels():
    """ファイル名から層への dict（classify と同じ割り当て。共通部品は -1）。"""
    level = {m: lv for lv, _, members in build.LAYERS for m in members}
    return level | {m: -1 for m in build.SHARED}


class UiImportsTest(unittest.TestCase):
    def test_ui_libraries(self):
        for uri in [
            "package:material_ui/material_ui.dart",
            "package:cupertino_ui/cupertino_ui.dart",
            "package:flutter/widgets.dart",
            "package:flutter/material.dart",
            "package:flutter/rendering.dart",
            "package:styled_text/styled_text.dart",
            "package:flutter_localizations/flutter_localizations.dart",
        ]:
            self.assertTrue(build.is_ui_import(uri), uri)

    def test_non_ui_libraries(self):
        for uri in [
            "package:flutter/foundation.dart",
            "package:flutter/services.dart",
            "dart:async",
            "dart:ui",
            "package:prime_fact/calculator/judge.dart",
            "package:shared_preferences/shared_preferences.dart",
            "package:flutter_test/flutter_test.dart",
        ]:
            self.assertFalse(build.is_ui_import(uri), uri)

    def test_every_dependency_is_classified(self):
        # 依存を足したら、Widget を提供するかを UI_PACKAGES / NON_UI_PACKAGES に書く
        deps = pubspec_dependencies(Path(__file__).parents[2] / "pubspec.yaml")
        classified = build.UI_PACKAGES | build.NON_UI_PACKAGES | {"flutter"}
        self.assertEqual(sorted(deps - classified), [])
        self.assertEqual(build.UI_PACKAGES & build.NON_UI_PACKAGES, set())

    def test_controller_importing_ui_is_reported(self):
        src = (
            "import 'package:flutter/foundation.dart';\n"
            'import "package:material_ui/material_ui.dart";\n'
            "import 'package:flutter/widgets.dart' show Text;\n"
        )
        self.assertEqual(
            build.ui_imports({"history_controller": src}, levels()),
            [
                ("history_controller", "package:flutter/widgets.dart"),
                ("history_controller", "package:material_ui/material_ui.dart"),
            ],
        )

    def test_pure_logic_and_shared_parts_are_checked(self):
        src = "import 'package:material_ui/material_ui.dart';\n"
        found = build.ui_imports({"judge": src, "date_key": src}, levels())
        self.assertEqual([n for n, _ in found], ["date_key", "judge"])

    def test_export_is_checked(self):
        src = "export 'package:flutter/widgets.dart';\n"
        self.assertEqual(len(build.ui_imports({"judge": src}, levels())), 1)

    def test_screens_and_entry_may_import_ui(self):
        src = "import 'package:material_ui/material_ui.dart';\n"
        sources = {"calculator_form": src, "home_page": src, "main": src}
        self.assertEqual(build.ui_imports(sources, levels()), [])

    def test_unassigned_file_is_left_to_the_unassigned_check(self):
        src = "import 'package:material_ui/material_ui.dart';\n"
        self.assertEqual(build.ui_imports({"new_file": src}, levels()), [])

    def test_allowed_file_may_import_ui(self):
        src = "import 'package:material_ui/material_ui.dart';\n"
        self.assertEqual(build.ui_imports({"share": src}, levels()), [])

    def test_allowed_files_are_in_a_ui_free_layer(self):
        # 画面の層に移ったファイルを許可したまま残さない
        level = levels()
        for name in build.UI_ALLOWED:
            self.assertIn(level.get(name), build.UI_FREE_LEVELS, name)


class CheckTest(unittest.TestCase):
    def run_check(self, data, sources=None):
        out = io.StringIO()
        with mock.patch.object(build, "stage"), mock.patch.object(
            build, "lakos_json", return_value=data
        ), mock.patch.object(
            build, "read_sources", return_value=sources or {}
        ), contextlib.redirect_stdout(out):
            code = build.check(Path("."))
        return code, out.getvalue()

    def test_clean_graph_passes(self):
        code, out = self.run_check(graph(("home_page", "judge"), ("main", "language")))
        self.assertEqual(code, 0)
        self.assertIn("OK", out)

    def test_violation_fails_with_an_error_annotation(self):
        code, out = self.run_check(graph(("judge", "home_page")))
        self.assertEqual(code, 1)
        self.assertIn("::error::依存の向きの違反: judge -> home_page", out)

    def test_cycle_fails(self):
        code, out = self.run_check(graph(("daily_banner", "daily_page"), acyclic=False))
        self.assertEqual(code, 1)
        self.assertIn("::error::循環依存", out)

    def test_folder_cycle_fails(self):
        data = folder_graph(
            ("calculator/calculator_form", "format/result_text"),
            ("format/result_text", "calculator/trivia"),
        )
        code, out = self.run_check(data)
        self.assertEqual(code, 1)
        self.assertIn(
            "::error::フォルダの循環依存: calculator / format"
            "（calculator_form -> result_text, result_text -> trivia）",
            out,
        )

    def test_unassigned_file_fails(self):
        # 割り当てのないファイルは、そのファイルが絡む違反を見逃すので落とす
        code, out = self.run_check(graph(("main", "new_file")))
        self.assertEqual(code, 1)
        self.assertIn("::error::層が未割り当て: new_file", out)

    def test_ui_import_in_a_controller_fails(self):
        code, out = self.run_check(
            graph(("home_page", "history_controller")),
            {"history_controller": "import 'package:material_ui/material_ui.dart';\n"},
        )
        self.assertEqual(code, 1)
        self.assertIn(
            "::error::Widget に依存しない層からの UI の import: "
            "history_controller -> package:material_ui/material_ui.dart",
            out,
        )


if __name__ == "__main__":
    unittest.main()
