#!/usr/bin/env python3
"""Extract SwiftUI auto-localized string literals into String Catalogs (.xcstrings).

Source language is Turkish (tr). English translations live in tools/strings_en.json
(key -> English). Re-run any time:

    python tools/extract_strings.py            # write catalogs
    python tools/extract_strings.py --check    # report missing translations / skipped strings, no writes

The scanner mimics what Xcode's compiler-based extraction produces for literals that SwiftUI
types as LocalizedStringKey: Text("…"), Button("…"), .navigationTitle("…") and so on, plus
String(localized: "…") in app code and the literals of NeYesemCore's `displayName` / `title` /
`message` properties (Core has no resources; the app localizes them via `String.localizedKey`).
Interpolations become format specifiers the way Xcode writes them:
Int -> %lld, Double/CGFloat -> %lf, Float -> %f, String/Text/Image/formatted values -> %@,
`\\(x, specifier: "%.1f")` -> the given specifier. When an interpolated expression's type
cannot be resolved with confidence, the string is skipped and listed in the report.
"""
from __future__ import annotations

import json
import re
import sys
from collections import OrderedDict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TRANSLATIONS = ROOT / "tools" / "strings_en.json"

APP_CATALOG = ROOT / "App" / "Resources" / "Localizable.xcstrings"
# catalog path -> source folders scanned for it
CATALOGS = {
    APP_CATALOG: [ROOT / "App" / "Sources", ROOT / "Widgets" / "Shared"],
    ROOT / "Widgets" / "Sources" / "Localizable.xcstrings": [ROOT / "Widgets" / "Sources", ROOT / "Widgets" / "Shared"],
}
# folders used only to resolve the types of interpolated expressions
TYPE_INDEX_DIRS = [
    ROOT / "App" / "Sources",
    ROOT / "Widgets",
    ROOT / "Shared",
    ROOT / "Packages" / "NeYesemCore" / "Sources",
]

VIEW_INITS = (
    "Text|Label|Button|Toggle|Section|NavigationLink|TextField|SecureField|Picker|Menu|"
    "LabeledContent|Stepper|ContentUnavailableView|DisclosureGroup|Link|GroupBox|ProgressView|"
    "ShareLink|Tab|ControlGroup|DatePicker"
)
MODIFIERS = (
    "navigationTitle|alert|confirmationDialog|accessibilityLabel|accessibilityHint|accessibilityValue|"
    "help|badge|configurationDisplayName|description|keyboardShortcutLabel"
)
CALL_RE = re.compile(
    r"(?<![\w.])(?:" + VIEW_INITS + r")\(\s*(?=[\"(!\w])"
    r"|\.(?:" + MODIFIERS + r")\(\s*(?=[\"(!\w])"
    r"|\bprompt:\s*(?=\")"
    r"|\bstatic\s+(?:var|let)\s+(?:title|description)\s*:\s*(?:LocalizedStringResource|IntentDescription)\s*=\s*(?=\")"
    r"|(?<![\w.])String\(\s*(?:localized|appLocalized):\s*(?=[\"(!\w])"
)

# NeYesemCore (no resources, Swift 6, built on Linux) returns Turkish display strings that the app
# localizes at display time (`String.localizedKey`). Every literal inside these computed properties
# of Core is a catalog key.
CORE_DIR = ROOT / "Packages" / "NeYesemCore" / "Sources"
CORE_KEY_PROPS = re.compile(r"\bvar\s+(?:displayName|title|message)\s*:\s*String\s*\{")

INT_TYPES = {"Int", "Int64", "Int32", "Int16", "Int8"}
DOUBLE_TYPES = {"Double", "CGFloat", "TimeInterval"}
STRING_TYPES = {"String", "Substring", "Text", "Image", "AttributedString", "LocalizedStringKey"}
STRING_FUNCS = {"formatted", "joined", "lowercased", "uppercased", "capitalized", "capitalizedTurkish",
                "trimmingCharacters", "replacingOccurrences", "description"}


# Interpolated expressions whose type the tiny index cannot decide (verified by hand).
OVERRIDES = {
    "code": "%@",                          # AIDiagnostics.lastFailure: String?
    "nutrition.kcal": "%lld",              # RecipeNutrition.kcal: Int
    "analysis.nutrition.kcal": "%lld",
    "record.analysis.nutrition.kcal": "%lld",
    "target.ingredient.name": "%@",
    "KnowledgeFormat.number(amount)": "%@",
    "KnowledgeFormat.number(result)": "%@",
    "row.usage": "%@",
    "row.label": "%@",
    "row.gasMark": "%@",
    "collection.name": "%@",
    "collection.emoji": "%@",
    "name": "%@",
    "total": "%lld",
    "entry.servings": "%lld",
    "barcode.code": "%@",
    "product.displayPrice": "%@",
    "product.periodSuffix": "%@",
    "recipe.cookingTimeMinutes": "%lld",
    "item.name": "%@",
}


def spec_for_type(type_name: str) -> str | None:
    t = type_name.strip().rstrip("?!")
    if t in INT_TYPES:
        return "%lld"
    if t in DOUBLE_TYPES:
        return "%lf"
    if t == "Float":
        return "%f"
    if t in STRING_TYPES:
        return "%@"
    return None


class TypeIndex:
    """Very small declaration index: name -> set of declared types, func name -> return types."""

    def __init__(self, dirs: list[Path], texts: list[str] | None = None, fallback: "TypeIndex | None" = None):
        self.props: dict[str, set[str]] = {}
        self.funcs: dict[str, set[str]] = {}
        self.fallback = fallback
        sources = list(texts or [])
        for d in dirs:
            sources.extend(f.read_text(encoding="utf-8") for f in d.rglob("*.swift"))
        decl = re.compile(r"\b(?:let|var)\s+(\w+)\s*:\s*([\w.]+[?!]?)")
        param = re.compile(r"[(,]\s*(?:_\s+)?(\w+)\s*:\s*([A-Z][\w.]*[?!]?)\s*(?=[,)=])")
        infer = re.compile(r"\b(?:let|var)\s+(\w+)\s*=\s*([^\n]+)")
        func = re.compile(r"\bfunc\s+(\w+)\b[^{\n]*?->\s*([\w.]+[?!]?)")
        computed = re.compile(r"\bvar\s+(\w+)\s*:\s*([\w.]+[?!]?)\s*\{")
        for src in sources:
            for _ in (0,):
                for m in decl.finditer(src):
                    self.props.setdefault(m.group(1), set()).add(m.group(2).split(".")[-1].rstrip("?!"))
                for m in computed.finditer(src):
                    self.props.setdefault(m.group(1), set()).add(m.group(2).split(".")[-1].rstrip("?!"))
                for m in param.finditer(src):
                    self.props.setdefault(m.group(1), set()).add(m.group(2).split(".")[-1].rstrip("?!"))
                for m in infer.finditer(src):
                    t = infer_literal_type(m.group(2))
                    if t:
                        self.props.setdefault(m.group(1), set()).add(t)
                for m in func.finditer(src):
                    self.funcs.setdefault(m.group(1), set()).add(m.group(2).split(".")[-1].rstrip("?!"))

    def prop(self, name: str) -> str | None:
        types = self.props.get(name)
        if types and len(types) == 1:
            return next(iter(types))
        if types is None and self.fallback:
            return self.fallback.prop(name)
        return None

    def func(self, name: str) -> str | None:
        types = self.funcs.get(name)
        if types and len(types) == 1:
            return next(iter(types))
        if types is None and self.fallback:
            return self.fallback.func(name)
        return None


def infer_literal_type(expr: str) -> str | None:
    e = expr.strip()
    if e.startswith('"'):
        return "String"
    if re.fullmatch(r"-?\d+", e):
        return "Int"
    if re.fullmatch(r"-?\d+\.\d+", e):
        return "Double"
    if re.search(r"\.count\s*$", e):
        return "Int"
    return None


def split_top_level(expr: str, sep: str = ",") -> list[str]:
    parts, depth, cur, in_str = [], 0, "", False
    for ch in expr:
        if ch == '"':
            in_str = not in_str
        if not in_str:
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
            elif ch == sep and depth == 0:
                parts.append(cur)
                cur = ""
                continue
        cur += ch
    parts.append(cur)
    return [p.strip() for p in parts]


def balanced(text: str) -> bool:
    depth = 0
    for ch in text:
        depth += ch == "("
        depth -= ch == ")"
        if depth < 0:
            return False
    return depth == 0


def resolve_spec(expr: str, index: TypeIndex) -> str | None:
    args = split_top_level(expr)
    if len(args) > 1:
        label = args[1].split(":", 1)[0].strip()
        if label == "specifier":
            m = re.search(r'"([^"]+)"', args[1])
            return m.group(1) if m else None
        if label in {"format", "style", "formatter"}:
            return "%@"
        return None
    e = args[0]
    if e in OVERRIDES:
        return OVERRIDES[e]
    whole_call = re.match(r"^(Int|Double|Float|CGFloat|String)\((.*)\)$", e, re.S)
    if whole_call and balanced(whole_call.group(2)):
        return spec_for_type(whole_call.group(1))
    if re.match(r"^(Text|Image)\(", e) or re.match(r"^String\(", e):
        return "%@"
    if re.fullmatch(r'[^"?]+\?\s*"[^"]*"\s*:\s*"[^"]*"', e):
        return "%@"
    if " ?? " in e:
        rhs = e.split(" ?? ", 1)[1].strip()
        if rhs.startswith('"'):
            return "%@"
        if re.fullmatch(r"-?\d+", rhs):
            return "%lld"
    # arithmetic: use the first operand
    m = re.match(r"^(.+?)\s[+\-*/]\s(.+)$", e)
    if m:
        left = resolve_spec(m.group(1), index)
        right_lit = infer_literal_type(m.group(2))
        if left in {"%lld", "%lf"}:
            return left
        if left is None and right_lit == "Int":
            return None
        return left
    if re.search(r"\.count$", e):
        return "%lld"
    call = re.match(r"^(?:[\w.]+\.)?(\w+)\((.*)\)$", e, re.S)
    if call:
        fname = call.group(1)
        if fname in STRING_FUNCS:
            return "%@"
        if fname in INT_TYPES | DOUBLE_TYPES | {"Float"} and e.startswith(fname + "("):
            return spec_for_type(fname)
        t = index.func(fname)
        return spec_for_type(t) if t else None
    if re.search(r"\.(formatted|joined|lowercased|uppercased)\(", e):
        return "%@"
    m = re.fullmatch(r"(?:[\w.()]+\.)?(\w+)", e)
    if m:
        t = index.prop(m.group(1))
        return spec_for_type(t) if t else None
    return None


ESCAPES = {"n": "\n", "t": "\t", '"': '"', "'": "'", "\\": "\\", "0": "\0", "r": "\r"}


def parse_literal(src: str, i: int, index: TypeIndex):
    """Parse a Swift string literal starting at src[i] == '"'. Returns (key, end, error)."""
    if src.startswith('"""', i):
        return None, i + 3, "multiline literal"
    j = i + 1
    out, error, has_interp = [], None, False
    while j < len(src):
        ch = src[j]
        if ch == '"':
            key = "".join(out)
            if not has_interp:
                key = key.replace("%%", "%")  # plain keys keep a literal percent sign
            return (key, j + 1, error)
        if ch == "\n":
            return None, j, "unterminated"
        if ch == "\\":
            nxt = src[j + 1]
            if nxt == "(":
                has_interp = True
                depth, k = 1, j + 2
                in_str = False
                while k < len(src) and depth:
                    c = src[k]
                    if c == '"' and src[k - 1] != "\\":
                        in_str = not in_str
                    elif not in_str:
                        depth += c == "("
                        depth -= c == ")"
                    k += 1
                expr = src[j + 2:k - 1]
                spec = resolve_spec(expr, index)
                if spec is None:
                    error = error or f"unresolved interpolation \\({expr})"
                    out.append("%@")
                else:
                    out.append(spec)
                j = k
                continue
            if nxt == "u":
                m = re.match(r"\\u\{([0-9a-fA-F]+)\}", src[j:])
                out.append(chr(int(m.group(1), 16)))
                j += len(m.group(0))
                continue
            out.append(ESCAPES.get(nxt, nxt))
            j += 2
            continue
        out.append("%%" if ch == "%" else ch)
        j += 1
    return None, j, "unterminated"


def literals_in_first_arg(src: str, start: int):
    """Yield literal start offsets in a call's first argument: a plain literal or `cond ? "a" : "b"`."""
    j = start
    if src[j] == '"':
        yield j
        return
    # ternary of two literals within the first argument (stop at the first top-level ',' or ')')
    depth, k = 0, j
    while k < len(src):
        c = src[k]
        if c == '"' and not src.startswith('"""', k):
            k = skip_literal(src, k)
            continue
        if c in "([":
            depth += 1
        elif c in ")]":
            if depth == 0:
                break
            depth -= 1
        elif c == "," and depth == 0:
            break
        elif c == "\n":
            break
        k += 1
    segment = src[j:k]
    m = re.fullmatch(r'[^"?]*\?\s*("(?:[^"\\]|\\.)*")\s*:\s*("(?:[^"\\]|\\.)*")\s*', segment, re.S)
    if m:
        yield j + m.start(1)
        yield j + m.start(2)


def skip_literal(src: str, i: int) -> int:
    """Offset just past the single-line string literal starting at src[i] == '"'."""
    j = i + 1
    while j < len(src) and src[j] not in '"\n':
        if src[j] == "\\" and src.startswith("\\(", j):
            depth, j = 1, j + 2
            while j < len(src) and depth:
                if src[j] == '"':
                    j = skip_literal(src, j)
                    continue
                depth += src[j] == "("
                depth -= src[j] == ")"
                j += 1
            continue
        j += 2 if src[j] == "\\" else 1
    return j + 1


def preview_cutoff(src: str) -> int:
    m = re.search(r"^#Preview|^struct \w+_Previews", src, re.M)
    return m.start() if m else len(src)


def has_letters(key: str) -> bool:
    stripped = re.sub(r"%(?:\d+\$)?[-+ 0#]*\d*(?:\.\d+)?(?:lld|ld|lf|llu|[@dfisu])", "", key)
    return any(ch.isalpha() for ch in stripped)


# Types of local bindings that cannot be inferred from declarations alone.
LOCAL_BINDING_TYPES = {
    "ChefView.swift": {"left": "Int"},
    "RecipeLibraryViews.swift": {"index": "Int"},
    "MealPlannerComponents.swift": {"index": "Int"},
    "PremiumStatusView.swift": {"freeLimit": "Int"},
    "ShoppingView.swift": {"title": "String"},
}


def scan(dirs: list[Path], index: TypeIndex):
    keys: "OrderedDict[str, list[str]]" = OrderedDict()
    skipped: list[tuple[str, str, str]] = []
    for d in dirs:
        for f in sorted(d.rglob("*.swift")):
            src = f.read_text(encoding="utf-8")
            file_index = TypeIndex([], [src], fallback=index)
            for name, type_name in LOCAL_BINDING_TYPES.get(f.name, {}).items():
                file_index.props.setdefault(name, {type_name})
            cutoff = preview_cutoff(src)
            rel = f.relative_to(ROOT).as_posix()
            for m in CALL_RE.finditer(src, 0, cutoff):
                line_start = src.rfind("\n", 0, m.start()) + 1
                if "//" in src[line_start:m.start()]:
                    continue
                if src.startswith("verbatim:", m.end()):
                    continue
                line_no = src.count("\n", 0, m.start()) + 1
                for lit in literals_in_first_arg(src, m.end()):
                    key, end, err = parse_literal(src, lit, file_index)
                    if key is None:
                        continue
                    after = src[end:end + 3].lstrip()
                    if after.startswith("+"):
                        continue  # concatenation -> plain String, not localized
                    if err:
                        skipped.append((f"{rel}:{line_no}", key, err))
                        continue
                    if not has_letters(key):
                        continue
                    keys.setdefault(key, []).append(f"{rel}:{line_no}")
    return keys, skipped


def scan_core(index: TypeIndex, keys: "OrderedDict[str, list[str]]", skipped: list) -> None:
    """Add the literals of Core display properties (CORE_KEY_PROPS) to `keys`."""
    for f in sorted(CORE_DIR.rglob("*.swift")):
        src = f.read_text(encoding="utf-8")
        file_index = TypeIndex([], [src], fallback=index)
        rel = f.relative_to(ROOT).as_posix()
        for m in CORE_KEY_PROPS.finditer(src):
            depth, k = 1, m.end()
            while k < len(src) and depth:
                if src[k] == '"':
                    lit_start = k
                    k = skip_literal(src, k)
                    key, _, err = parse_literal(src, lit_start, file_index)
                    line_no = src.count("\n", 0, lit_start) + 1
                    if key is None or not has_letters(key):
                        continue
                    if err:
                        skipped.append((f"{rel}:{line_no}", key, err))
                        continue
                    keys.setdefault(key, []).append(f"{rel}:{line_no}")
                    continue
                depth += src[k] == "{"
                depth -= src[k] == "}"
                k += 1


SPEC_RE = re.compile(r"%(?:(\d+)\$)?([-+ 0#]*\d*(?:\.\d+)?(?:lld|ld|lf|llu|[@dfisu]))|%%")


def specifiers(s: str) -> list[str]:
    """Argument types in argument order; positional (%2$@) specifiers are put back in place."""
    found, seq = [], 0
    for m in SPEC_RE.finditer(s):
        if m.group(0) == "%%":
            continue
        seq += 1
        pos = int(m.group(1)) if m.group(1) else seq
        found.append((pos, m.group(2)))
    return [t for _, t in sorted(found)]


def translation_forms(value) -> list[str]:
    return list(value.values()) if isinstance(value, dict) else [value]


def localization(value) -> dict:
    if isinstance(value, dict):  # plural variations: {"one": ..., "other": ...}
        return {"variations": {"plural": {
            form: {"stringUnit": {"state": "translated", "value": text}} for form, text in value.items()
        }}}
    return {"stringUnit": {"state": "translated", "value": value}}


def build_catalog(keys, translations, existing: dict) -> dict:
    strings = OrderedDict()
    for key in sorted(keys, key=lambda k: k.casefold()):
        entry: dict = {}
        en = translations.get(key)
        if en is not None:
            entry["localizations"] = {"en": localization(en)}
        else:
            prev_en = existing.get("strings", {}).get(key, {}).get("localizations", {}).get("en")
            if prev_en:  # keep a translation added directly in Xcode
                entry["localizations"] = {"en": prev_en}
        # Bundle fallback is English. Ship the actual Turkish source strings too,
        # including system-hosted controls that do not use LocalizedBundle.
        entry.setdefault("localizations", {})["tr"] = localization(key)
        strings[key] = entry
    return {"sourceLanguage": "tr", "strings": strings, "version": "1.0"}


def main() -> int:
    if "--help" in sys.argv or "-h" in sys.argv:
        print(__doc__)
        return 0
    check_only = "--check" in sys.argv
    index = TypeIndex(TYPE_INDEX_DIRS)
    translations = json.loads(TRANSLATIONS.read_text(encoding="utf-8")) if TRANSLATIONS.exists() else {}
    problems = 0
    all_keys: set[str] = set()
    for catalog_path, dirs in CATALOGS.items():
        keys, skipped = scan(dirs, index)
        if catalog_path == APP_CATALOG:
            scan_core(index, keys, skipped)
        all_keys.update(keys)
        missing = [k for k in keys if k not in translations]
        mismatched = [k for k in keys if k in translations
                      and any(specifiers(k) != specifiers(t) for t in translation_forms(translations[k]))]
        print(f"== {catalog_path.relative_to(ROOT).as_posix()}: {len(keys)} keys, "
              f"{len(missing)} missing, {len(mismatched)} specifier mismatches, {len(skipped)} skipped")
        for k in missing:
            print(f"  MISSING {json.dumps(k, ensure_ascii=False)}  @ {keys[k][0]}")
        for k in mismatched:
            print(f"  MISMATCH {json.dumps(k, ensure_ascii=False)} -> {json.dumps(translations[k], ensure_ascii=False)}")
        for loc, key, err in skipped:
            print(f"  SKIPPED {loc} {json.dumps(key, ensure_ascii=False)} ({err})")
        problems += len(mismatched)
        if not check_only:
            existing = json.loads(catalog_path.read_text(encoding="utf-8")) if catalog_path.exists() else {}
            catalog = build_catalog(keys, translations, existing)
            catalog_path.parent.mkdir(parents=True, exist_ok=True)
            catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    unused = sorted(set(translations) - all_keys)
    if unused:
        print(f"== {len(unused)} translations not matched by any source string (stale):")
        for k in unused:
            print(f"  STALE {json.dumps(k, ensure_ascii=False)}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
