#!/usr/bin/env python3
"""SwiftTaste command line: check, contrast, validate, shoot, targets, sheet, hook. Python 3.9+, no dependencies."""
import argparse
import colorsys
import contextlib
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Dict, Iterator, List, NamedTuple, Optional, Sequence, Set, Tuple

LEVELS = ("basic", "pro", "bold", "wild")
VARIANTS = ("light", "dark", "large", "empty", "bottom")
STILL = "still"  # with Reduce Motion
MIN_TARGET = 44  # points, from the Human Interface Guidelines
TARGETS_FILE = "tmp/swifttaste-targets.json"
FILL = re.compile(r"fill(\d{1,3})")
TASTE_FILE = "swifttaste.json"
LAB_DIR = "TasteLab"
SKIP_DIRS = {".git", ".build", "DerivedData", "Pods", "Carthage", "node_modules", "build"}
NAMED = ("red", "orange", "yellow", "green", "mint", "teal", "cyan", "blue", "indigo", "purple", "pink", "brown", "gray",
         "white", "black", "clear", "primary", "secondary")
VIVID = set(NAMED[:12])

HEX = re.compile(r"\b0x([0-9A-Fa-f]{6})\b|\"#([0-9A-Fa-f]{6})\"")
NUMBER = r"(\d*\.?\d+(?:\s*/\s*\d+(?:\.\d+)?)?)"
COLOR_INIT = r"\b(?:UI)?Color\(\s*(?:\.\w+,\s*)?"
RGB = re.compile(COLOR_INIT + rf"red:\s*{NUMBER},\s*green:\s*{NUMBER},\s*blue:\s*{NUMBER}\s*[,)]")
HSB = re.compile(COLOR_INIT + rf"hue:\s*{NUMBER},\s*saturation:\s*{NUMBER},\s*brightness:\s*{NUMBER}\s*[,)]")
GRAY = re.compile(COLOR_INIT + rf"white:\s*{NUMBER}\s*[,)]")
COMPONENTS = re.compile(COLOR_INIT + r"(?:red|hue|white):")
NAMED_COLOR = re.compile(
    r"\bColor\.(%s)\b|(?:foregroundStyle|foregroundColor|tint|fill|stroke|strokeBorder|background|shadow\(color:)\(?\s*\.(%s)\b"
    % ("|".join(NAMED), "|".join(NAMED)))
RADIUS = re.compile(r"\b(?:cornerRadius|topLeadingRadius|topTrailingRadius|bottomLeadingRadius|bottomTrailingRadius):\s*(\d+(?:\.\d+)?)"
                    r"|\.cornerRadius\(\s*(\d+(?:\.\d+)?)")
FONT_SIZE = re.compile(r"\.system\(\s*size:\s*([^,)\n]+)")
SCALED = re.compile(r"@ScaledMetric(?:\([^)\n]*\))?[^\n=]*?\bvar\s+(\w+)")
GRADIENT = re.compile(r"Gradient\(.{0,240}?\)", re.S)
CARD = re.compile(r"\.background\([^\n]*(?:RoundedRectangle\(|\.rect\(cornerRadius)")
# Only characters that are drawn as emoji. Text symbols such as a check mark or a star outline are fine.
EMOJI = re.compile("[\U0001F1E6-\U0001F1FF\U0001F300-\U0001FAFF\u231A\u231B\u23E9-\u23EC\u23F0\u23F3\u2614\u2615\u2648-\u2653\u267F"
                   "\u2693\u26A1\u26AA\u26AB\u26BD\u26BE\u26C4\u26C5\u26CE\u26D4\u26EA\u26F2\u26F3\u26F5\u26FA\u26FD\u2705\u270A\u270B\u2728"
                   "\u274C\u274E\u2753-\u2755\u2757\u2795-\u2797\u27B0\u27BF\u2B50\u2B55]|[\u2600-\u27BF]\uFE0F")
SAMPLE_FILE = re.compile(r"(?:Preview|Sample|Mock|Fixture)|Tests(?![a-z])")
PREVIEW = re.compile(r"^\s*(?:#Preview\b|struct \w+: PreviewProvider)", re.M)
DYNAMIC_COLOR = re.compile(r"\bUIColor\s*(?:\(\s*dynamicProvider:\s*)?\{(?!\s*@Sendable)")
NOT_A_CLOSURE = re.compile(r"(?:->|\bextension|\b(?:var|let)\s+\w+\s*:|\bclass\s+\w+\s*:)\s*$")
ENDLESS = re.compile(r"\brepeatForever\b|\bTimelineView\(\s*\.animation\b|\brepeating:\s*true\b|\bphaseAnimator\((?![^{\n]*\btrigger:)")
STRING = re.compile(r'"(?:\\.|[^"\\\n])*"')
IGNORE = re.compile(r"swifttaste:ignore((?:\s+T\d{3})*)")


class Finding(NamedTuple):
    file: str
    line: int
    rule: str
    severity: str
    message: str


class TasteError(Exception):
    """A problem the user can fix; printed without a traceback."""


# --- Colors ---------------------------------------------------------------------------------------------------------

def parse_hex(value: str) -> Tuple[int, int, int]:
    match = re.fullmatch(r"(?:#|0x)?([0-9A-Fa-f]{6})", value.strip())
    if not match:
        raise TasteError(f"Not a color: {value!r}. Use six hex digits, for example #0B6E8A.")
    number = int(match.group(1), 16)
    return number >> 16, number >> 8 & 255, number & 255


def contrast(first: str, second: str) -> float:
    """WCAG 2 contrast ratio, 1 to 21."""
    def luminance(color: str) -> float:
        parts = [c / 255 for c in parse_hex(color)]
        r, g, b = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in parts]
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    low, high = sorted((luminance(first), luminance(second)))
    return (high + 0.05) / (low + 0.05)


def value_of(text: str) -> float:
    top, _, bottom = text.partition("/")
    return float(top) / (float(bottom) or 1) if bottom else float(top)


def literal_colors(code: str) -> List[Tuple[int, Tuple[int, int, int], int]]:
    """Offset, RGB value and tolerance of every color written as hex or numbers. Decimals are rounded, so they get one step."""
    found = [(m.start(), parse_hex(m.group(1) or m.group(2)), 0) for m in HEX.finditer(code)]
    for pattern in (RGB, HSB, GRAY):
        for match in pattern.finditer(code):
            parts = [min(1.0, value_of(v)) for v in match.groups()]
            if pattern is HSB:
                parts = list(colorsys.hsv_to_rgb(*parts))
            r, g, b = [round(c * 255) for c in (parts * 3)[:3]]
            found.append((match.start(), (r, g, b), 1))
    return sorted(found)


def vivid_hues(colors: List[Tuple[int, int, int]]) -> List[int]:
    """Clearly different hues. A light and a dark version of one color count once."""
    hues = []
    for color in colors:
        hue, saturation, brightness = colorsys.rgb_to_hsv(*[c / 255 for c in color])
        if saturation >= 0.4 and brightness >= 0.4:
            hues.append(round(hue * 360))
    groups: List[int] = []
    for hue in sorted(hues):
        if not any(min(abs(hue - g), 360 - abs(hue - g)) <= 25 for g in groups):
            groups.append(hue)
    return groups


# --- Taste file -----------------------------------------------------------------------------------------------------

def find_taste(start: Path) -> Optional[Path]:
    start = start.resolve()
    for folder in [start, *start.parents] if start.is_dir() else start.parents:
        if (folder / TASTE_FILE).is_file():
            return folder / TASTE_FILE
        if (folder / ".git").exists():
            return None
    return None


def load_taste(path: Path) -> dict:
    try:
        taste = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        raise TasteError(f"Cannot read {path}: {error}")
    if not isinstance(taste, dict):
        raise TasteError(f"{path} must contain a JSON object.")
    return taste


def validate_taste(taste: dict) -> List[str]:
    problems = []
    if taste.get("version") != 1:
        problems.append("version must be 1")
    if taste.get("level") not in LEVELS:
        problems.append("level must be one of " + ", ".join(LEVELS))
    colors = taste.get("colors")
    if not isinstance(colors, dict) or not colors:
        return problems + ["colors must name at least one color"]
    valid = {}
    for name, pair in colors.items():
        try:
            valid[name] = {mode: "#%02X%02X%02X" % parse_hex(str(pair[mode])) for mode in ("light", "dark")}
        except (TasteError, KeyError, TypeError):
            problems.append(f"colors.{name} needs a light and a dark value such as #0B6E8A")
    radii = taste.get("radii", [])
    if not isinstance(radii, list) or not all(isinstance(r, (int, float)) and not isinstance(r, bool) for r in radii):
        problems.append("radii must be a list of numbers")
    system = taste.get("systemColors", [])
    if not isinstance(system, list) or not all(name in NAMED for name in system):
        problems.append("systemColors may only contain: " + ", ".join(NAMED))
    rules = taste.get("contrast", [])
    for rule in rules if isinstance(rules, list) else [None]:
        if not isinstance(rule, dict) or rule.get("text") not in colors or rule.get("on") not in colors:
            problems.append("each contrast rule needs 'text' and 'on', both names from colors")
            continue
        if rule["text"] not in valid or rule["on"] not in valid:
            continue
        minimum = rule.get("min", 4.5)
        if not isinstance(minimum, (int, float)) or isinstance(minimum, bool):
            problems.append(f"contrast {rule['text']} on {rule['on']}: min must be a number")
            continue
        for mode in ("light", "dark"):
            ratio = contrast(valid[rule["text"]][mode], valid[rule["on"]][mode])
            if ratio < minimum:
                problems.append(f"{rule['text']} on {rule['on']} ({mode}) has contrast {ratio:.2f}, needs {minimum}")
    return problems


# --- Source check ---------------------------------------------------------------------------------------------------

def strip_comments(source: str) -> str:
    """Blanks comments but keeps strings and line numbers."""
    pattern = re.compile(r'"""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*[\s\S]*?\*/')
    return pattern.sub(lambda m: m.group() if m.group().startswith('"') else re.sub(r"[^\n]", " ", m.group()), source)


def button_spans(code: str) -> List[Tuple[int, str]]:
    """Start offset and text of every Button including its trailing closures and modifiers."""
    spans = []
    for match in re.finditer(r"\bButton\s*[({]", code):
        index = match.end() - 1
        while index < len(code) and code[index] in "({":
            depth = 0
            while index < len(code):
                if code[index] == '"':
                    text = STRING.match(code, index)
                    index = text.end() if text else index + 1
                    continue
                depth += (code[index] in "({[") - (code[index] in ")}]")
                index += 1
                if depth == 0:
                    break
            follow = re.compile(r"\s*(?:label:\s*(?=\{)|(?=\{)|\.\w+\s*(?=[({]))").match(code, index)
            if not follow:
                break
            index = follow.end()
        spans.append((match.start(), code[match.start():index]))
    return spans


def number(value: str) -> str:
    return str(float(value)).rstrip("0").rstrip(".")


def check_source(name: str, source: str, taste: Optional[dict]) -> Tuple[List[Finding], Dict[str, set]]:
    code = strip_comments(source)
    lines = source.splitlines()
    ignored = {}
    for index, line in enumerate(lines, 1):
        match = IGNORE.search(line)
        if match:
            ignored[index] = set(match.group(1).split()) or {"all"}
    findings: List[Finding] = []

    def add(offset: int, rule: str, severity: str, message: str) -> None:
        line = code.count("\n", 0, offset) + 1
        if not ignored.get(line, set()) & {rule, "all"}:
            findings.append(Finding(name, line, rule, severity, message))

    named = {(m.group(1) or m.group(2)): m.start() for m in reversed(list(NAMED_COLOR.finditer(code)))}
    radii = {number(m.group(1) or m.group(2)): m.start() for m in reversed(list(RADIUS.finditer(code)))}
    literals = literal_colors(code)
    if taste:
        colors = taste.get("colors") or {}
        allowed = [parse_hex(str(v)) for pair in colors.values() if isinstance(pair, dict) for v in pair.values()]
        for offset, color, tolerance in literals:
            if not any(max(abs(a - b) for a, b in zip(color, known)) <= tolerance for known in allowed):
                add(offset, "T001", "error", "#%02X%02X%02X is not in %s." % (*color, TASTE_FILE))
        for match in NAMED_COLOR.finditer(code):
            color = match.group(1) or match.group(2)
            if color not in taste.get("systemColors", []):
                add(match.start(), "T002", "error", f".{color} is not in systemColors of {TASTE_FILE}.")
        permitted = {number(str(r)) for r in taste.get("radii", [])}
        for match in RADIUS.finditer(code):
            value = number(match.group(1) or match.group(2))
            if "radii" in taste and value not in permitted:
                add(match.start(), "T005", "error", f"Corner radius {value} is not in {TASTE_FILE}.")
    for match in GRADIENT.finditer(code):
        used = set(re.findall(r"\.(\w+)", match.group()))
        if used & {"purple", "indigo"} and used & {"blue", "pink", "cyan"} and not used & {"red", "orange", "yellow", "green"}:
            add(match.start(), "T003", "warning", "Purple gradient, the most common generated look. Pick a color with a reason.")
    cards = list(CARD.finditer(code))
    if len(cards) >= 4:
        add(cards[0].start(), "T004", "warning", f"{len(cards)} rounded card backgrounds in one file. Rank the content and group with space.")
    scaled = set(SCALED.findall(code))
    unsure_fonts = 0
    for match in FONT_SIZE.finditer(code):
        words = set(re.findall(r"[A-Za-z_]\w*", match.group(1)))
        if words & scaled:
            continue
        if not words or any(re.search(rf"\b{word}\s*(?::\s*\w+\s*)?=\s*\d", code) for word in words):
            add(match.start(), "T006", "warning", "Fixed font size ignores Dynamic Type. Use a text style or @ScaledMetric.")
        else:
            unsure_fonts += 1
    preview = PREVIEW.search(code)
    interface = "" if SAMPLE_FILE.search(Path(name).name) else code[:preview.start()] if preview else code
    for match in STRING.finditer(interface):
        if EMOJI.search(match.group()):
            add(match.start(), "T007", "warning", "Emoji in interface text. Use an SF Symbol or plain words.")
    for offset, text in button_spans(code):
        if "Image(systemName:" in text and not re.search(r"\bText\(|\bLabel\(|accessibilityLabel", text):
            add(offset, "T008", "warning", "Icon-only button without accessibilityLabel.")
    for match in DYNAMIC_COLOR.finditer(code):
        if not NOT_A_CLOSURE.search(code[max(0, match.start() - 80):match.start()]):
            add(match.start(), "T009", "warning", "Light/dark UIColor closure without @Sendable. With main-actor default isolation it can crash "
                "while SwiftUI animates. Write UIColor { @Sendable traits in ... }.")
    endless = ENDLESS.search(code)
    if endless and not re.search("reduceMotion", code, re.I):
        add(endless.start(), "T010", "warning", "Endless animation, and this file never asks for Reduce Motion. "
            "Read accessibilityReduceMotion and let the picture stand still.")
    unsure_colors = len(COMPONENTS.findall(code)) - sum(len(p.findall(code)) for p in (RGB, HSB, GRAY))
    return findings, {"named": set(named) & VIVID, "radii": set(radii), "colors": {color for _, color, _ in literals},
                      "unsure": {("font sizes", unsure_fonts), ("colors", unsure_colors)}}


def swift_files(path: Path) -> List[Path]:
    if path.is_file():
        return [path]
    if not path.is_dir():
        raise TasteError(f"Not found: {path}")
    found = []
    for folder, folders, files in os.walk(path):
        folders[:] = sorted(f for f in folders if f not in SKIP_DIRS and not f.endswith((".xcodeproj", ".xcassets")))
        found += [Path(folder, f) for f in sorted(files) if f.endswith(".swift")]
    return found


def check(path: Path, taste: Optional[dict]) -> Tuple[List[Finding], List[str]]:
    """Findings, and what the checker saw but could not judge."""
    files = swift_files(path)
    if not files:
        raise TasteError(f"No Swift files in {path}.")
    findings: List[Finding] = []
    named: Set[str] = set()
    radii: Set[str] = set()
    colors: Set[Tuple[int, int, int]] = set()
    unsure: Dict[str, int] = {}
    for file in files:
        found, facts = check_source(str(file), file.read_text(encoding="utf-8", errors="replace"), taste)
        findings += found
        for kind, count in facts["unsure"]:
            unsure[kind] = unsure.get(kind, 0) + count
        if LAB_DIR not in file.parts:  # the lab holds several palettes on purpose
            named |= facts["named"]
            radii |= facts["radii"]
            colors |= facts["colors"]
    if not taste:
        hues = vivid_hues(sorted(colors))
        if len(named) + len(hues) >= 4:
            names = sorted(named) + ([f"{len(hues)} custom"] if hues else [])
            findings.append(Finding(str(path), 0, "T002", "warning", f"{len(named) + len(hues)} different vivid colors: {', '.join(names)}. One accent is usually enough."))
        if len(radii) > 3:
            findings.append(Finding(str(path), 0, "T005", "warning", f"{len(radii)} different corner radii: {', '.join(sorted(radii, key=float))}."))
    return findings, [f"{kind} ({count})" for kind, count in sorted(unsure.items()) if count]


# --- Simulator ------------------------------------------------------------------------------------------------------

def run(*command: str) -> str:
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=120)
    except FileNotFoundError:
        raise TasteError(f"{command[0]} not found. This command needs macOS with Xcode.")
    except subprocess.TimeoutExpired:
        raise TasteError(f"Timed out: {' '.join(command[:4])}")
    if result.returncode:
        raise TasteError((result.stderr or result.stdout).strip() or f"Failed: {' '.join(command[:4])}")
    return result.stdout.strip()


def sheet_tool() -> str:
    """Compiles sheet.swift once per version and returns the path of the program."""
    source = Path(__file__).with_name("sheet.swift")
    digest = hashlib.sha256(source.read_bytes()).hexdigest()[:12]
    folder = Path(tempfile.gettempdir(), f"swifttaste-{os.getuid()}")
    folder.mkdir(mode=0o700, exist_ok=True)
    if folder.is_symlink() or folder.stat().st_uid != os.getuid():
        raise TasteError(f"{folder} belongs to someone else.")
    program = folder / f"sheet-{digest}"
    if not program.exists():
        partial = folder / f"sheet-{digest}-{os.getpid()}"
        run("xcrun", "swiftc", "-O", str(source), "-o", str(partial))
        partial.replace(program)
    return str(program)


def require_booted(device: str) -> None:
    listed = json.loads(run("xcrun", "simctl", "list", "devices", "-j"))["devices"]
    matching = [d for group in listed.values() for d in group if device in (d["udid"], d["name"], d["state"].lower())]
    if not matching:
        raise TasteError(f"No simulator {device}. List them with: xcrun simctl list devices available")
    if not any(d["state"] == "Booted" for d in matching):
        raise TasteError(f"Simulator {device} is not booted. Start it with: xcrun simctl boot {device}")


@contextlib.contextmanager
def accessibility(device: str, *keys: str) -> Iterator[None]:
    """Switches accessibility settings of the Simulator on, and back to what they were. Apps read them when they start."""
    defaults = ("xcrun", "simctl", "spawn", device, "defaults")
    before = {}
    try:
        for key in keys:
            try:
                before[key] = run(*defaults, "read", "com.apple.Accessibility", key)
            except TasteError:
                before[key] = None  # never set
            run(*defaults, "write", "com.apple.Accessibility", key, "-bool", "true")
        yield
    finally:
        for key, value in before.items():
            change = ["delete", "com.apple.Accessibility", key] if value is None else \
                ["write", "com.apple.Accessibility", key, "-bool", "true" if value == "1" else "false"]
            subprocess.run([*defaults, *change], capture_output=True)


def lit_display(device: str, tool: str) -> List[str]:
    """Screenshot options for the display that is on. Folding phones have two, and simctl refuses to choose. The other one is black."""
    screens = re.split(r"Screen ID:", run("xcrun", "simctl", "io", device, "enumerate"))[1:]
    built_in = [screen.split()[0] for screen in screens if re.search(r"Screen Type:\s*Integrated", screen)]
    if len(built_in) < 2:
        return []
    with tempfile.TemporaryDirectory() as folder:
        for screen_id in built_in:
            option, target = f"--display={screen_id}", Path(folder, f"{screen_id}.png")
            run("xcrun", "simctl", "io", device, "screenshot", option, str(target))
            if subprocess.run([tool, "blank", str(target)]).returncode != 3:
                return [option]
    raise TasteError("Every display of this simulator is black. Wake it up first.")


def launch_arguments(variant: str) -> List[str]:
    extra = []
    for part in variant.split("+"):
        fill = FILL.fullmatch(part)
        extra += {"empty": ["-swifttasteEmpty", "YES"], "bottom": ["-swifttasteBottom", "YES"]}.get(part, [])
        extra += ["-swifttasteFill", fill.group(1)] if fill else []
    return extra


def capture(device: str, target: Path, tool: str, wait: float, display: Sequence[str] = ()) -> bool:
    """Waits until the screen stands still. False if it kept moving, for example because of a continuous animation."""
    time.sleep(wait)
    previous, seen = None, 0
    for _ in range(12):
        run("xcrun", "simctl", "io", device, "screenshot", *display, str(target))
        if subprocess.run([tool, "blank", str(target)]).returncode != 3:
            current = hashlib.sha256(target.read_bytes()).digest()
            if current == previous:
                return True
            previous, seen = current, seen + 1
            if seen == 5:
                return False
        time.sleep(0.5)
    raise TasteError(f"{target.stem} stays blank. Does the app start with -swifttaste {target.stem.partition('-')[0]}?")


def shoot(args: argparse.Namespace) -> List[Path]:
    levels = [v.strip() for v in args.levels.split(",") if v.strip()]
    variants = [v.strip() for v in args.variants.split(",") if v.strip()]
    unknown = [v for v in levels if v not in ("before", *LEVELS)]
    unknown += [v for v in variants if not all(part in (*VARIANTS, STILL) or FILL.fullmatch(part) for part in v.split("+"))]
    if unknown or not levels or not variants:
        raise TasteError(f"Unknown or missing value {', '.join(unknown)}. Levels: before, {', '.join(LEVELS)}. "
                         f"Variants: {', '.join(VARIANTS)}, {STILL}, fill0 to fill999, or several joined like large+bottom.")
    require_booted(args.device)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    tool = sheet_tool()
    simctl = ("xcrun", "simctl")
    start = (*simctl, "launch", "--terminate-running-process", args.device, args.bundle_id, "-swifttaste")
    appearance = run(*simctl, "ui", args.device, "appearance")
    text_size = run(*simctl, "ui", args.device, "content_size")
    shots = []
    try:
        if args.clock:
            run(*simctl, "status_bar", args.device, "override", "--time", args.clock)
        # The first launch may show a "back to other app" link in the status bar, later ones do not.
        # It names a level like every launch, so the real app with its real data never starts.
        run(*start, levels[0], *args.app_args)
        time.sleep(1)
        display = lit_display(args.device, tool)
        for variant in variants:
            parts = variant.split("+")
            run(*simctl, "ui", args.device, "appearance", "dark" if "dark" in parts else "light")
            run(*simctl, "ui", args.device, "content_size", "accessibility-large" if "large" in parts else "large")
            with accessibility(args.device, "ReduceMotionEnabled") if STILL in parts else contextlib.nullcontext():
                for level in levels:
                    run(*start, level, *launch_arguments(variant), *args.app_args)
                    target = out / f"{level}-{variant}.png"
                    still = capture(args.device, target, tool, args.wait, display)
                    shots.append(target)
                    note = "" if still else " (moves although Reduce Motion is on)" if STILL in parts else " (still moving)"
                    print(f"{target}{note}")
    finally:
        # Leave the Simulator as we found it.
        for setting, value in (("appearance", appearance), ("content_size", text_size)):
            subprocess.run([*simctl, "ui", args.device, setting, value], capture_output=True)
        if args.clock:
            subprocess.run([*simctl, "status_bar", args.device, "clear"], capture_output=True)
    return shots


def targets(args: argparse.Namespace) -> bool:
    """Asks the running lab for the size of every button. True if all are large enough to tap."""
    levels = [v.strip() for v in args.levels.split(",") if v.strip()]
    unknown = [v for v in levels if v not in ("before", *LEVELS)]
    if unknown or not levels:
        raise TasteError(f"Unknown or missing level {', '.join(unknown)}. Levels: before, {', '.join(LEVELS)}.")
    require_booted(args.device)
    simctl = ("xcrun", "simctl")
    answer = Path(run(*simctl, "get_app_container", args.device, args.bundle_id, "data"), TARGETS_FILE)
    fine = True
    # SwiftUI only describes its buttons while an accessibility client is around.
    with accessibility(args.device, "AccessibilityEnabled", "ApplicationAccessibilityEnabled"):
        for level in levels:
            answer.unlink(missing_ok=True)
            run(*simctl, "launch", "--terminate-running-process", args.device, args.bundle_id, "-swifttaste", level,
                "-swifttasteTargets", "YES", *args.app_args)
            for _ in range(20):
                if answer.exists():
                    break
                time.sleep(0.5)
            else:
                raise TasteError(f"{level} did not report its buttons. The lab needs writeTargets(), see references/lab.md.")
            buttons = json.loads(answer.read_text(encoding="utf-8"))
            small = [b for b in buttons if min(b["width"], b["height"]) < MIN_TARGET - 0.5]
            for b in small:
                print(f"{level}: \"{b['label']}\" is {b['width']:.0f} by {b['height']:.0f} points, needs {MIN_TARGET} by {MIN_TARGET}")
            print(f"{level}: {len(buttons)} own buttons, {len(small)} too small")
            fine = fine and not small
    answer.unlink(missing_ok=True)
    return fine


# --- Hook -----------------------------------------------------------------------------------------------------------

def hook(stream) -> Optional[dict]:
    """PostToolUse: names lock violations in the Swift file that was just edited. Silent without a taste file."""
    data = json.load(stream)
    file = Path((data.get("tool_input") or {}).get("file_path") or "")
    if file.suffix != ".swift" or not file.is_file():
        return None
    lock = find_taste(file)
    if not lock:
        return None
    findings, _ = check_source(file.name, file.read_text(encoding="utf-8", errors="replace"), load_taste(lock))
    errors = [f for f in findings if f.severity == "error"]
    if not errors:
        return None
    listed = "\n".join(f"{f.file}:{f.line} {f.rule} {f.message}" for f in errors[:8])
    more = f"\n… and {len(errors) - 8} more" if len(errors) > 8 else ""
    return {"hookSpecificOutput": {"hookEventName": "PostToolUse",
                                   "additionalContext": f"SwiftTaste: this file leaves the locked style in {lock}.\n{listed}{more}"}}


# --- Command line ---------------------------------------------------------------------------------------------------

def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="taste.py", description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    p = commands.add_parser("check", help="find style drift and generic patterns in Swift files")
    p.add_argument("path", nargs="?", default=".")
    p.add_argument("--json", action="store_true")
    p.add_argument("--strict", action="store_true", help="warnings fail too")
    p = commands.add_parser("contrast", help="measure two colors")
    p.add_argument("text")
    p.add_argument("background")
    p = commands.add_parser("validate", help=f"check {TASTE_FILE}")
    p.add_argument("path", nargs="?", default=".")
    p = commands.add_parser("shoot", help="screenshot every level in the Simulator")
    p.add_argument("--bundle-id", required=True)
    p.add_argument("--device", required=True, help="UDID of a booted simulator with the app installed")
    p.add_argument("--levels", default="before," + ",".join(LEVELS))
    p.add_argument("--variants", default=",".join(VARIANTS), help="also still (Reduce Motion), fill0 to fill999, or joined: large+bottom")
    p.add_argument("--out", default="taste-shots")
    p.add_argument("--wait", type=float, default=2.0, help="seconds before the first look; then it waits until the screen stands still")
    p.add_argument("--clock", metavar="9:41", help="time in the status bar while shooting")
    p.add_argument("app_args", nargs="*", help="after --: more launch arguments for the app")
    p = commands.add_parser("targets", help="measure the buttons of every level in the Simulator")
    p.add_argument("--bundle-id", required=True)
    p.add_argument("--device", required=True, help="UDID of a booted simulator with the app installed")
    p.add_argument("--levels", default=",".join(LEVELS))
    p.add_argument("app_args", nargs="*", help="after --: more launch arguments for the app")
    p = commands.add_parser("sheet", help="place screenshots side by side")
    p.add_argument("out")
    p.add_argument("images", nargs="+", metavar="image[=label]")
    p.add_argument("--height", type=int, default=1400)
    commands.add_parser("hook", help="used by the Claude Code plugin")
    args = parser.parse_args(argv)

    if args.command == "hook":
        # A design helper must never get in the way of an edit.
        try:
            answer = hook(sys.stdin)
        except Exception:
            return 0
        if answer:
            print(json.dumps(answer))
        return 0
    try:
        if args.command == "contrast":
            ratio = contrast(args.text, args.background)
            print(f"{ratio:.2f}:1  body text {'ok' if ratio >= 4.5 else 'too low'}, large text {'ok' if ratio >= 3 else 'too low'}")
            return 0 if ratio >= 4.5 else 1
        if args.command == "validate":
            path = find_taste(Path(args.path))
            if not path:
                raise TasteError(f"No {TASTE_FILE} found.")
            problems = validate_taste(load_taste(path))
            print("\n".join(problems) if problems else f"{path} is valid.")
            return 1 if problems else 0
        if args.command == "check":
            lock = find_taste(Path(args.path))
            taste = load_taste(lock) if lock else None
            if taste is not None and validate_taste(taste):
                raise TasteError(f"{lock} is not valid. Run: taste.py validate")
            findings, unsure = check(Path(args.path), taste)
            errors = sum(f.severity == "error" for f in findings)
            if args.json:
                print(json.dumps([f._asdict() for f in findings], indent=2))
            else:
                for f in findings:
                    print(f"{f.file}:{f.line}: {f.severity} {f.rule} {f.message}")
                print(f"{errors} errors, {len(findings) - errors} warnings ({'locked to ' + str(lock) if lock else 'no ' + TASTE_FILE})")
                if unsure:
                    print(f"not checked, set through variables: {', '.join(unsure)}")
            return 1 if errors or (args.strict and findings) else 0
        if args.command == "targets":
            return 0 if targets(args) else 1
        if args.command == "shoot":
            shoot(args)
        else:
            run(sheet_tool(), "compose", args.out, str(args.height), *args.images)
            print(args.out)
        return 0
    except TasteError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
