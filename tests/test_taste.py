import contextlib
import io
import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
SKILL = ROOT / "skills" / "swifttaste"
sys.path.insert(0, str(SKILL / "scripts"))
import taste  # noqa: E402

LOCK = {
    "version": 1, "level": "pro",
    "colors": {"paper": {"light": "#FFFFFF", "dark": "#000000"}, "ink": {"light": "#111111", "dark": "#EEEEEE"}},
    "systemColors": ["clear"], "radii": [3, 12.5],
    "contrast": [{"text": "ink", "on": "paper", "min": 7}],
}


def rules(source, lock=None):
    return [f.rule for f in taste.check_source("A.swift", source, lock)[0]]


def cli(*args, stdin=""):
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err), mock.patch("sys.stdin", io.StringIO(stdin)):
        code = taste.main(list(args))
    return code, out.getvalue(), err.getvalue()


class Colors(unittest.TestCase):
    def test_known_contrast(self):
        self.assertAlmostEqual(taste.contrast("#000000", "#FFFFFF"), 21, places=5)
        self.assertAlmostEqual(taste.contrast("#777777", "#FFFFFF"), 4.48, places=2)
        self.assertEqual(taste.contrast("#123456", "0x123456"), 1)

    def test_bad_color(self):
        for value in ("#FFF", "red", "", "#GGGGGG"):
            with self.assertRaises(taste.TasteError):
                taste.parse_hex(value)

    def test_exit_codes(self):
        self.assertEqual(cli("contrast", "#000000", "#FFFFFF")[0], 0)
        self.assertEqual(cli("contrast", "#999999", "#FFFFFF")[0], 1)
        self.assertEqual(cli("contrast", "nope", "#FFFFFF")[0], 2)


class Lock(unittest.TestCase):
    def test_valid(self):
        self.assertEqual(taste.validate_taste(LOCK), [])

    def test_each_problem_is_named(self):
        cases = {
            "version": {"version": 2}, "level": {"level": "crazy"}, "colors must": {"colors": {}},
            "colors.ink": {"colors": {"ink": {"light": "#111111"}}, "contrast": []},
            "radii": {"radii": ["big"]}, "systemColors": {"systemColors": ["turquoise"]},
            "contrast rule": {"contrast": [{"text": "ink", "on": "nowhere"}]},
            "min must": {"contrast": [{"text": "ink", "on": "paper", "min": "high"}]},
            "has contrast": {"contrast": [{"text": "paper", "on": "paper"}]},
        }
        for expected, change in cases.items():
            with self.subTest(expected):
                self.assertIn(expected, "\n".join(taste.validate_taste({**LOCK, **change})))

    def test_wrong_types_do_not_crash(self):
        for value in (None, 3, "x", [], {}):
            for field in LOCK:
                with self.subTest(field=field, value=value):
                    taste.validate_taste({**LOCK, field: value})


class Source(unittest.TestCase):
    def test_colors_outside_the_lock(self):
        self.assertEqual(rules("Color(hex: 0x111111)", LOCK), [])
        self.assertEqual(rules("Color(hex: 0x111112)", LOCK), ["T001"])
        self.assertEqual(rules('Color("#abcdef")', LOCK), ["T001"])
        self.assertEqual(rules("x.foregroundStyle(.orange); y.fill(.clear)", LOCK), ["T002"])
        self.assertEqual(rules("Color.purple", LOCK), ["T002"])

    def test_colors_written_as_numbers(self):
        for source in ("Color(red: 0.067, green: 17 / 255, blue: 17.0/255.0)", "Color(white: 1)", "UIColor(red: 0, green: 0, blue: 0, alpha: 1)",
                       "Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.5)", "Color(hue: 0.3, saturation: 0, brightness: 1)"):
            with self.subTest(source):
                self.assertEqual(rules(source, LOCK), [])
        for source in ("Color(red: 0.36, green: 0.61, blue: 1)", "Color(white: 0.5)", "Color(hue: 0.6, saturation: 1, brightness: 1)"):
            with self.subTest(source):
                self.assertEqual(rules(source, LOCK), ["T001"])

    def test_vivid_hues_count_light_and_dark_once(self):
        self.assertEqual(len(taste.vivid_hues([(0x0B, 0x6E, 0x8A), (0x55, 0xBB, 0xD6), (0x12, 0x16, 0x17), (255, 255, 255)])), 1)
        self.assertEqual(len(taste.vivid_hues([(92, 156, 255), (250, 120, 90), (250, 200, 60), (80, 190, 120)])), 4)

    def test_radii(self):
        self.assertEqual(rules("RoundedRectangle(cornerRadius: 3)", LOCK), [])
        self.assertEqual(rules(".rect(cornerRadius: 12.5)", LOCK), [])
        self.assertEqual(rules(".rect(cornerRadius: 30)", LOCK), ["T005"])
        self.assertEqual(rules("x.cornerRadius(8)", LOCK), ["T005"])
        self.assertEqual(rules("x.cornerRadius(8)", {**LOCK, "radii": []}), ["T005"])
        self.assertEqual(rules("x.cornerRadius(8)", {k: v for k, v in LOCK.items() if k != "radii"}), [])

    def test_no_lock_means_no_lock_rules(self):
        self.assertEqual(rules("Color(hex: 0xABCDEF).cornerRadius(8)"), [])

    def test_generic_patterns(self):
        self.assertEqual(rules("LinearGradient(colors: [.purple, .blue], startPoint: .top, endPoint: .bottom)"), ["T003"])
        self.assertEqual(rules("LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom)"), [])
        self.assertEqual(rules("LinearGradient(colors: [.purple, .pink, .orange], startPoint: .top, endPoint: .bottom)"), [])
        card = "x.background(.white, in: RoundedRectangle(cornerRadius: 16))\n"
        self.assertEqual(rules(card * 3), [])
        self.assertEqual(rules(card * 4), ["T004"])
        self.assertEqual(rules(".font(.system(size: 17))"), ["T006"])
        self.assertEqual(rules(".font(.system(size: figure))"), [])
        self.assertEqual(rules('Text("Drink 💧")'), ["T007"])

    def test_font_sizes_in_variables(self):
        scaled = "@ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 84\n"
        self.assertEqual(rules(scaled + ".system(size: figure)"), [])
        self.assertEqual(rules(scaled + ".system(size: figure * 0.5, weight: .bold)"), [])
        self.assertEqual(rules("let figure: CGFloat = 220\n.system(size: figure)"), ["T006"])
        self.assertEqual(rules("func number(size: CGFloat = 220) { x.system(size: size) }"), ["T006"])

    def test_emoji_only_where_people_see_it(self):
        self.assertEqual(rules('Text("✓ ★")'), [])
        self.assertEqual(rules('Text("✅")'), ["T007"])
        self.assertEqual(rules('Text("❤\ufe0f")'), ["T007"])
        self.assertEqual(rules('Text("Hi")\n#Preview {\n Text("🎉") }'), [])
        self.assertEqual(taste.check_source("SampleData.swift", 'let a = "🎉"', None)[0], [])

    def test_dynamic_colors(self):
        self.assertEqual(rules("Color(uiColor: UIColor { $0.isDark ? a : b })"), ["T009"])
        self.assertEqual(rules("UIColor(dynamicProvider: { traits in a })"), ["T009"])
        self.assertEqual(rules("Color(uiColor: UIColor { @Sendable traits in a })"), [])
        self.assertEqual(rules("var a: UIColor { b }\nfunc c() -> UIColor { d }\nextension UIColor { }"), [])

    def test_endless_animation(self):
        for code in (".animation(.linear.repeatForever(), value: on)", "TimelineView(.animation(minimumInterval: 0.1)) { _ in }",
                     ".phaseAnimator([1, 2]) { view, phase in view }", ".keyframeAnimator(initialValue: 0, repeating: true) { }"):
            self.assertEqual(rules(code), ["T010"], code)
            self.assertEqual(rules("@Environment(\\.accessibilityReduceMotion) private var reduceMotion\n" + code), [], code)
        for code in (".animation(.bouncy, value: score)", "TimelineView(.everyMinute) { _ in }", ".phaseAnimator([1, 2], trigger: count) { }",
                     "// repeatForever"):
            self.assertEqual(rules(code), [], code)

    def test_icon_only_buttons(self):
        icon = 'Button(action: add) { Image(systemName: "plus") }'
        self.assertEqual(rules(icon), ["T008"])
        self.assertEqual(rules(icon + '.buttonStyle(.plain)\n.accessibilityLabel("Add")'), [])
        self.assertEqual(rules('Button { add() } label: { Image(systemName: "plus") }'), ["T008"])
        self.assertEqual(rules('Button { add() } label: { Image(systemName: "plus"); Text("Add") }'), [])
        self.assertEqual(rules('Button("Add", systemImage: "plus", action: add)'), [])
        self.assertEqual(rules('Button { print(")}") } label: { Image(systemName: "x") }'), ["T008"])

    def test_comments_and_ignores(self):
        self.assertEqual(rules("// Color(hex: 0xABCDEF)\n/* .cornerRadius(9) */", LOCK), [])
        self.assertEqual(rules("Color(hex: 0xABCDEF) // swifttaste:ignore T001 brand logo", LOCK), [])
        self.assertEqual(rules("Color(hex: 0xABCDEF) // swifttaste:ignore T005", LOCK), ["T001"])
        self.assertEqual(rules("Color(hex: 0xABCDEF) // swifttaste:ignore", LOCK), [])

    def test_line_numbers_survive_comments(self):
        found, _ = taste.check_source("A.swift", "/* one\ntwo */\nlet url = \"https://a.b\"\nColor(hex: 0xABCDEF)", LOCK)
        self.assertEqual([f.line for f in found], [4])

    def test_unfinished_code_does_not_hang(self):
        for source in ("Button {", 'Button(action: { "', "Gradient(", "/* open", "Button" * 500):
            rules(source, LOCK)


class Files(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        (self.root / "App").mkdir()
        self.file = self.root / "App" / "A.swift"
        self.file.write_text("Color(hex: 0xABCDEF)\n", encoding="utf-8")

    def lock(self, content=None):
        (self.root / "swifttaste.json").write_text(json.dumps(LOCK) if content is None else content, encoding="utf-8")

    def hook(self, path):
        return cli("hook", stdin=json.dumps({"tool_input": {"file_path": str(path)}}))

    def test_check_with_and_without_lock(self):
        self.assertEqual(cli("check", str(self.root))[0], 0)
        self.lock()
        code, out, _ = cli("check", str(self.root), "--json")
        self.assertEqual((code, json.loads(out)[0]["rule"]), (1, "T001"))

    def test_strict_fails_on_warnings(self):
        self.file.write_text(".font(.system(size: 17))", encoding="utf-8")
        self.assertEqual(cli("check", str(self.root))[0], 0)
        self.assertEqual(cli("check", str(self.root), "--strict")[0], 1)

    def test_too_many_colors_across_files(self):
        self.file.write_text("Color.red; Color.green", encoding="utf-8")
        (self.root / "B.swift").write_text("Color.pink; Color.blue", encoding="utf-8")
        self.assertIn("4 different vivid colors", cli("check", str(self.root))[1])

    def test_custom_colors_count_but_the_lab_does_not(self):
        source = "Color(hex: 0x5C9CFF); Color(hex: 0xFA785A); Color(red: 0.98, green: 0.78, blue: 0.24); Color.green"
        (self.root / "TasteLab").mkdir()
        lab = self.root / "TasteLab" / "B.swift"
        lab.write_text(source, encoding="utf-8")
        self.assertNotIn("T002", cli("check", str(self.root))[1])
        lab.rename(self.root / "B.swift")
        self.assertIn("4 different vivid colors: green, 3 custom", cli("check", str(self.root))[1])

    def test_says_what_it_could_not_check(self):
        self.file.write_text(".system(size: size); Color(red: r, green: g, blue: b)", encoding="utf-8")
        self.assertIn("not checked, set through variables: colors (1), font sizes (1)", cli("check", str(self.root))[1])

    def test_skips_build_folders(self):
        (self.root / "DerivedData").mkdir()
        (self.root / "DerivedData" / "B.swift").write_text("", encoding="utf-8")
        self.assertEqual(taste.swift_files(self.root), [self.file])

    def test_user_errors(self):
        self.assertEqual(cli("check", str(self.root / "missing"))[0], 2)
        self.assertEqual(cli("validate", str(self.root))[0], 2)
        self.lock("{ broken")
        self.assertEqual(cli("check", str(self.root))[0], 2)

    def test_lock_search_stops_at_repository(self):
        self.lock()
        self.assertEqual(taste.find_taste(self.file), self.root / "swifttaste.json")
        (self.root / "App" / ".git").mkdir()
        self.assertIsNone(taste.find_taste(self.file))

    def test_hook_reports_only_violations(self):
        self.assertEqual(self.hook(self.file), (0, "", ""))
        self.lock()
        code, out, _ = self.hook(self.file)
        answer = json.loads(out)["hookSpecificOutput"]
        self.assertEqual((code, answer["hookEventName"]), (0, "PostToolUse"))
        self.assertIn("A.swift:1 T001", answer["additionalContext"])
        self.file.write_text("Color(hex: 0x111111)", encoding="utf-8")
        self.assertEqual(self.hook(self.file), (0, "", ""))

    def test_hook_never_fails(self):
        self.lock("{ broken")
        self.assertEqual(self.hook(self.file), (0, "", ""))
        for stdin in ("", "[]", "{}", '{"tool_input": null}'):
            self.assertEqual(cli("hook", stdin=stdin), (0, "", ""))


DEVICES = json.dumps({"devices": {"iOS": [{"udid": "X", "name": "iPhone", "state": "Booted"}, {"udid": "OFF", "name": "iPad", "state": "Shutdown"}]}})


class Shoot(unittest.TestCase):
    def shoot(self, *args, pictures=(b"a",)):
        """Runs shoot with a fake Simulator. Every launch shows the pictures in turn, then repeats the last one."""
        launches, state = [], {"count": 0}

        def fake_run(*command):
            if "launch" in command:
                launches.append(list(command[command.index("a.b") + 1:]))
                state["count"] = 0
            if "screenshot" in command:
                Path(command[-1]).write_bytes(pictures[min(state["count"], len(pictures) - 1)])
                state["count"] += 1
            return DEVICES if "list" in command else ""

        with tempfile.TemporaryDirectory() as out, mock.patch.object(taste, "run", fake_run), \
                mock.patch.object(taste, "sheet_tool", lambda: "sheet"), mock.patch("time.sleep"), \
                mock.patch.object(taste.subprocess, "run", return_value=mock.Mock(returncode=0)):
            code, printed, err = cli("shoot", "--bundle-id", "a.b", "--device", "X", "--out", out, *args)
        return code, printed, err, launches

    def test_never_starts_the_real_app(self):
        code, _, _, launches = self.shoot("--levels", "pro,wild", "--variants", "light", "--", "-goal", "3")
        self.assertEqual(code, 0)
        self.assertEqual(launches, [["-swifttaste", level, "-goal", "3"] for level in ("pro", "pro", "wild")])

    def test_joined_variants(self):
        launches = self.shoot("--levels", "pro", "--variants", "large+bottom,fill115,empty")[3]
        self.assertEqual(launches[1:], [["-swifttaste", "pro", "-swifttasteBottom", "YES"], ["-swifttaste", "pro", "-swifttasteFill", "115"],
                                        ["-swifttaste", "pro", "-swifttasteEmpty", "YES"]])

    def test_waits_until_the_screen_stands_still(self):
        self.assertNotIn("still moving", self.shoot("--levels", "pro", "--variants", "light", pictures=(b"1", b"2", b"3"))[1])
        self.assertIn("still moving", self.shoot("--levels", "wild", "--variants", "light", pictures=[bytes([n]) for n in range(9)])[1])

    def test_names_the_problem_with_the_simulator(self):
        with mock.patch.object(taste, "run", lambda *command: DEVICES):
            for device, problem in (("OFF", "not booted"), ("nope", "No simulator")):
                code, _, err = cli("shoot", "--bundle-id", "a.b", "--device", device)
                self.assertEqual(code, 2)
                self.assertIn(problem, err)

    def test_restores_simulator_after_failure(self):
        def fake_run(*command):
            if "list" in command:
                return DEVICES
            if "screenshot" in command:
                raise taste.TasteError("no screen")
            return {"appearance": "dark", "content_size": "small"}.get(command[-1], "")

        with tempfile.TemporaryDirectory() as out, mock.patch.object(taste, "run", fake_run), \
                mock.patch.object(taste, "sheet_tool", lambda: "sheet"), mock.patch("time.sleep"), \
                mock.patch.object(taste.subprocess, "run") as restore:
            code, _, err = cli("shoot", "--bundle-id", "a.b", "--device", "X", "--levels", "pro", "--variants", "light", "--out", out)
        self.assertEqual((code, err), (2, "error: no screen\n"))
        self.assertEqual([c.args[0][-2:] for c in restore.call_args_list], [["appearance", "dark"], ["content_size", "small"]])

    def test_picks_the_display_that_is_on(self):
        screens = "Screen ID: 1\n Screen Type: Integrated\n Screen ID: 2\n Screen Type: TVOut\n Screen ID: 3\n Screen Type: Integrated\n"

        def display(listing, black):
            def fake_run(*command):
                return listing if command[-1] == "enumerate" else ""

            def blank(command):
                return mock.Mock(returncode=3 if Path(command[-1]).stem in black else 0)

            with mock.patch.object(taste, "run", fake_run), mock.patch.object(taste.subprocess, "run", blank):
                return taste.lit_display("X", "sheet")

        self.assertEqual(display(screens, {"3"}), ["--display=1"])
        self.assertEqual(display(screens, {"1"}), ["--display=3"])
        self.assertEqual(display(screens[:60], set()), [])
        with self.assertRaises(taste.TasteError):
            display(screens, {"1", "3"})

    def test_accessibility_settings_are_put_back(self):
        def fake_run(*command):
            if command[-2:] == ("com.apple.Accessibility", "New"):
                raise taste.TasteError("does not exist")
            return "0"

        with mock.patch.object(taste, "run", fake_run), mock.patch.object(taste.subprocess, "run") as restore:
            with self.assertRaises(KeyError), taste.accessibility("X", "Old", "New"):
                raise KeyError
        self.assertEqual([c.args[0][5:] for c in restore.call_args_list],
                         [["write", "com.apple.Accessibility", "Old", "-bool", "false"], ["delete", "com.apple.Accessibility", "New"]])

    def test_measures_buttons(self):
        def targets(buttons):
            with tempfile.TemporaryDirectory() as container:
                Path(container, "tmp").mkdir()

                def fake_run(*command):
                    if "launch" in command and buttons is not None:
                        Path(container, taste.TARGETS_FILE).write_text(json.dumps(buttons))
                    return DEVICES if "list" in command else container if "get_app_container" in command else "0"

                with mock.patch.object(taste, "run", fake_run), mock.patch.object(taste.subprocess, "run"), mock.patch("time.sleep"):
                    return cli("targets", "--bundle-id", "a.b", "--device", "X", "--levels", "pro")

        large, small = {"label": "Add", "width": 44, "height": 43.7}, {"label": "Skip", "width": 90, "height": 20}
        self.assertEqual(targets([large])[:2], (0, "pro: 1 own buttons, 0 too small\n"))
        code, printed, _ = targets([large, small])
        self.assertEqual(code, 1)
        self.assertIn('"Skip" is 90 by 20 points', printed)
        code, _, err = targets(None)
        self.assertEqual(code, 2)
        self.assertIn("writeTargets", err)

    def test_rejects_unknown_values(self):
        for option, value in (("--levels", "huge"), ("--variants", "dark+sideways"), ("--variants", "fill"), ("--variants", "fill1000")):
            code, _, err = cli("shoot", "--bundle-id", "a.b", "--device", "X", option, value)
            self.assertEqual(code, 2)
            self.assertIn(value, err)


@unittest.skipUnless(sys.platform == "darwin", "needs macOS")
class Sheet(unittest.TestCase):
    def test_compose_and_blank(self):
        image = str(next((ROOT / "docs").glob("*.png")))
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder, "out.png")
            self.assertEqual(cli("sheet", str(out), f"{image}=A = B", image, "--height", "200")[0], 0)
            self.assertTrue(out.read_bytes().startswith(b"\x89PNG"))
            self.assertEqual(cli("sheet", str(out), "missing.png")[0], 2)
        self.assertEqual(subprocess.run([taste.sheet_tool(), "blank", image]).returncode, 0)


class Repository(unittest.TestCase):
    def test_manifests(self):
        plugin = json.loads((ROOT / ".claude-plugin/plugin.json").read_text())
        market = json.loads((ROOT / ".claude-plugin/marketplace.json").read_text())
        self.assertEqual(plugin["name"], market["plugins"][0]["name"])
        command = json.loads((ROOT / "hooks/hooks.json").read_text())["hooks"]["PostToolUse"][0]["hooks"][0]["command"]
        script = re.search(r"\$\{CLAUDE_PLUGIN_ROOT\}/([^\"]+)", command).group(1)
        self.assertTrue((ROOT / script).is_file())

    def test_links_in_documents(self):
        for page in [p for p in ROOT.rglob("*.md") if ".git" not in p.parts]:
            for link in re.findall(r"\]\((?!https?:|#)([^)#\s]+)|src=\"(?!https?:)([^\"]+)\"", page.read_text(encoding="utf-8")):
                target = link[0] or link[1]
                with self.subTest(page=page.name, link=target):
                    self.assertTrue((page.parent / target).exists())

    def test_documented_lab_matches_the_example(self):
        guide = (SKILL / "references/lab.md").read_text(encoding="utf-8")
        example = (ROOT / "examples/Sip/Sip/TasteLab/TasteLab.swift").read_text(encoding="utf-8")
        for helper in ("scrollToEnd", "writeTargets"):
            code = re.search(rf"@MainActor\nfunc {helper}\(.*?\n}}\n", example, re.S).group()
            self.assertIn(code, guide)

    def test_documented_lock_is_valid(self):
        text = (SKILL / "references/taste-file.md").read_text(encoding="utf-8")
        self.assertEqual(taste.validate_taste(json.loads(re.search(r"```json\n(.*?)```", text, re.S).group(1))), [])

    def test_example_follows_its_own_lock(self):
        lock = taste.load_taste(ROOT / "examples/Sip/swifttaste.json")
        self.assertEqual(taste.validate_taste(lock), [])
        self.assertEqual(taste.check(ROOT / "examples/Sip/Sip/Screens", lock)[0], [])
        before, _ = taste.check(ROOT / "examples/Sip/Sip/TasteLab/BeforeScreen.swift", lock)
        self.assertLessEqual({"T002", "T003", "T005", "T007", "T008"}, {f.rule for f in before})


if __name__ == "__main__":
    unittest.main()
