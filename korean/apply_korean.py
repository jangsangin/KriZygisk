#!/usr/bin/env python3
"""Add Korean to a KriZygisk source tree (upstream krilikd-factory/KriZygisk).

Usage: apply_korean.py SRC_DIR [--ko ko.json] [--extras] [--update-json URL] [--version-suffix=-ko]

--extras also teaches the WebUI tests about the fifth language and lists Korean in the docs.

ko.json maps every WebUI key to {"en": <English source>, "ko": <Korean>}. A key whose English
source changed upstream, or a new key, is translated with the Claude API when ANTHROPIC_API_KEY
is set (and written back to ko.json); without a key the old Korean text, or else the English
text, is used and the key is listed as untranslated. Safe to run twice.
"""
import argparse
import json
import os
import re
import subprocess
import sys

PH = re.compile(r"\{[a-z]+\}")
DUMP_JS = r"""
const s = require("fs").readFileSync(process.argv[1], "utf8");
const m = s.match(/const I18N = (\{[\s\S]*?\n\});/);
if (!m) { console.error("I18N table not found"); process.exit(1); }
process.stdout.write(JSON.stringify(eval("(" + m[1] + ")")));
"""


def die(msg):
    sys.exit("apply_korean: " + msg)


def placeholders(text):
    return sorted(PH.findall(text))


def dump_i18n(script_path):
    out = subprocess.run(["node", "-e", DUMP_JS, script_path], check=True, capture_output=True, text=True)
    return json.loads(out.stdout)


def translate(pending, done):
    """pending: {key: English}. Returns {key: Korean} for the keys Claude translated."""
    import anthropic

    examples = dict(list(done.items())[:40])
    schema = {
        "type": "object",
        "properties": {k: {"type": "string"} for k in pending},
        "required": list(pending),
        "additionalProperties": False,
    }
    prompt = (
        "Translate these UI strings of KriZygisk's WebUI into natural, concise Korean. KriZygisk is a "
        "Zygisk implementation (an Android root module for KernelSU, APatch and Magisk); the WebUI shows "
        "status and settings.\n"
        "Rules: keep every placeholder such as {n} or {names} exactly; keep product and technical names "
        "(KriZygisk, Zygisk, Zygote, KernelSU, Magisk, DenyList, SUSFS, inotify, resetprop, OnePlus, ABI, "
        "SDK, PLT, file names, property names) as written; match the style of the existing translations.\n\n"
        "Existing translations (English -> Korean), for style:\n"
        + json.dumps(examples, ensure_ascii=False, indent=1)
        + "\n\nTranslate (key -> English):\n"
        + json.dumps(pending, ensure_ascii=False, indent=1)
        + "\n\nAnswer with an object mapping each key to its Korean text."
    )
    client = anthropic.Anthropic()
    response = client.beta.messages.create(
        model="claude-opus-5-5",
        max_tokens=16000,
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
        output_config={"effort": "medium", "format": {"type": "json_schema", "schema": schema}},
        messages=[{"role": "user", "content": prompt}],
    )
    if response.stop_reason != "end_turn":
        print(f"apply_korean: translation stopped ({response.stop_reason}); keeping fallbacks", file=sys.stderr)
        return {}
    text = "".join(block.text for block in response.content if block.type == "text")
    result = json.loads(text)
    return {k: v for k, v in result.items() if k in pending and isinstance(v, str) and v.strip()}


def patch_script(path, ko_values):
    s = open(path, encoding="utf-8").read()
    # Drop a ko block from an earlier run, then insert the fresh one before the table's end.
    s = re.sub(r"\n  ko: \{\n[\s\S]*?\n  \},(?=\n)", "", s)
    m = re.search(r"const I18N = \{[\s\S]*?(\n\};)", s)
    if not m:
        die("I18N table not found in script.js")
    block = "\n  ko: {\n" + "".join(
        f"    {k}: {json.dumps(v, ensure_ascii=False)},\n" for k, v in ko_values.items()
    ) + "  },"
    s = s[: m.start(1)] + block + s[m.start(1):]

    # System language ko-* picks Korean (inserted before the function's final default).
    if 'language.startsWith("ko")' not in s:
        fn = re.search(r"function pickInitialLanguage\(\) \{[\s\S]*?\n(  return \"[a-z]+\";\n)\}", s)
        if not fn:
            die("pickInitialLanguage() not found in script.js")
        ins = '  if (language.startsWith("ko")) {\n    return "ko";\n  }\n'
        s = s[: fn.start(1)] + ins + s[fn.start(1):]
    open(path, "w", encoding="utf-8").write(s)


def patch_html(path):
    s = open(path, encoding="utf-8").read()
    if 'data-lang="ko"' in s:
        return
    buttons = list(re.finditer(r"^([ \t]*)<button[^>\n]*data-lang=\"[a-z]+\"[^\n]*</button>\n", s, re.M))
    if not buttons:
        die("language buttons not found in index.html")
    last = buttons[-1]
    s = s[: last.end()] + f'{last.group(1)}<button type="button" data-lang="ko" lang="ko">한국어</button>\n' + s[last.end():]
    open(path, "w", encoding="utf-8").write(s)


def patch_module_prop(path, update_json):
    s = open(path, encoding="utf-8").read()
    s, n = re.subn(r"^updateJson=.*$", f"updateJson={update_json}", s, flags=re.M)
    if not n:
        s = s.rstrip("\n") + f"\nupdateJson={update_json}\n"
    open(path, "w", encoding="utf-8").write(s)


def patch_version(path, suffix):
    s = open(path, encoding="utf-8").read()
    s, n = re.subn(r'(val verName by extra\("v[^"]*?)(?:' + re.escape(suffix) + r')?("\))', r"\1" + suffix + r"\2", s, count=1)
    if not n:
        die("verName not found in build.gradle.kts")
    open(path, "w", encoding="utf-8").write(s)


def patch_text(path, pairs, regex=False):
    """Best effort: each (old, new) is applied once if found; misses are reported, not fatal."""
    if not os.path.exists(path):
        return
    s = open(path, encoding="utf-8").read()
    for old, new in pairs:
        if regex:
            s2 = re.sub(old, new, s)
        else:
            s2 = s.replace(old, new, 1)
        if s2 == s and not regex:
            print(f"apply_korean: note: {os.path.basename(path)}: not found: {old[:70]}")
        s = s2
    open(path, "w", encoding="utf-8").write(s)


def patch_extras(src):
    web = os.path.join(src, "module", "src", "webroot")
    patch_text(os.path.join(web, "script.js"), [
        ("except for a Chinese system language.", "except for a Chinese, Arabic or Korean system language."),
        ("// Four languages: Russian, English, Chinese and Arabic.", "// Five languages: Russian, English, Chinese, Arabic and Korean."),
    ])
    test = os.path.join(src, "module", "test", "webui", "run.js")
    if os.path.exists(test) and "RU/KO key parity" not in open(test, encoding="utf-8").read():
        patch_text(test, [
            ("ar: Object.keys(I18N.ar),", "ar: Object.keys(I18N.ar), ko: Object.keys(I18N.ko),"),
            ("['en', 'zh', 'ar'].some", "['en', 'zh', 'ar', 'ko'].some"),
            ("'ar,en,ru,zh', 'exactly four languages: '", "'ar,en,ko,ru,zh', 'exactly five languages: '"),
            ("=== 'ru,en,zh,ar', 'language selector RU, EN, 中文, العربية')",
             "=== 'ru,en,zh,ar,ko', 'language selector RU, EN, 中文, العربية, 한국어')"),
            ("['ar-SA system', { navLang: 'ar-SA' }, 'ar'],",
             "['ar-SA system', { navLang: 'ar-SA' }, 'ar'], ['ko-KR system', { navLang: 'ko-KR' }, 'ko'], "
             "['saved ko', { storage: { 'krizygisk.lang': 'ko' }, navLang: 'en-US' }, 'ko'],"),
            ("for (const lang of ['ru', 'en', 'ar']) for", "for (const lang of ['ru', 'en', 'ar', 'ko']) for"),
        ])
        patch_text(test, [(
            r"(\n( *)ok\(!diff\(r\.ru, r\.ar\)[^\n]*\n)",
            r"\1\2ok(!diff(r.ru, r.ko).length && !diff(r.ko, r.ru).length, 'RU/KO key parity: ' + diff(r.ru, r.ko) + ' / ' + diff(r.ko, r.ru));\n",
        )], regex=True)
    docs = [os.path.join(src, n) for n in ("README.md", "UPSTREAM.md")]
    # Release notes: only the current version's, not the history of older releases.
    gradle = open(os.path.join(src, "build.gradle.kts"), encoding="utf-8").read()
    ver = (re.search(r'val verName by extra\("(v[^"]*)"\)', gradle) or [None, ""])[1]
    for root, _, files in os.walk(os.path.join(src, "docs")):
        if os.path.basename(root) == "release-notes":
            files = [f for f in files if f == f"{ver}.md"]
        docs += [os.path.join(root, f) for f in files if f.endswith(".md")]
    for path in docs:
        patch_text(path, [
            (r"Four languages: Russian", "Five languages: Russian"),
            (r"Chinese and Arabic( \(RTL\))?", r"Chinese, Arabic\1 and Korean"),
            (r"Chinese, Arabic \(RTL\)\*\*", "Chinese, Arabic (RTL), Korean**"),
            (r"китайский и арабский( \(RTL\))?", r"китайский, арабский\1 и корейский"),
            (r"китайский, арабский \(RTL\)\*\*", "китайский, арабский (RTL), корейский**"),
        ], regex=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("--ko", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "ko.json"))
    ap.add_argument("--extras", action="store_true")
    ap.add_argument("--update-json")
    ap.add_argument("--version-suffix")
    args = ap.parse_args()

    web = os.path.join(args.src, "module", "src", "webroot")
    script = os.path.join(web, "script.js")
    i18n = dump_i18n(script)
    en = i18n.get("en") or die("no English table")
    store = json.load(open(args.ko, encoding="utf-8"))

    pending = {k: v for k, v in en.items() if k not in store or store[k]["en"] != v}
    if pending and os.environ.get("ANTHROPIC_API_KEY"):
        done = {store[k]["en"]: store[k]["ko"] for k in en if k not in pending and k in store}
        try:
            for k, v in translate(pending, done).items():
                if placeholders(v) == placeholders(pending[k]):
                    store[k] = {"en": pending[k], "ko": v}
                    del pending[k]
        except Exception as e:  # keep building with fallbacks
            print(f"apply_korean: translation failed: {e}", file=sys.stderr)
        json.dump(store, open(args.ko, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        open(args.ko, "a", encoding="utf-8").write("\n")

    ko = {}
    for k, v in en.items():
        old = store.get(k, {}).get("ko")
        ko[k] = old if old and placeholders(old) == placeholders(v) else v
    patch_script(script, ko)
    patch_html(os.path.join(web, "index.html"))
    if args.extras:
        patch_extras(args.src)
    if args.update_json:
        patch_module_prop(os.path.join(args.src, "module", "src", "module.prop"), args.update_json)
    if args.version_suffix:
        patch_version(os.path.join(args.src, "build.gradle.kts"), args.version_suffix)

    check = dump_i18n(script)
    if list(check.get("ko", {})) != list(en):
        die("Korean keys do not match English after patching")
    subprocess.run(["node", "--check", script], check=True)
    print(f"apply_korean: {len(en)} keys, {len(en) - len(pending)} translated")
    if pending:
        print("apply_korean: untranslated (old Korean or English shown): " + ", ".join(pending))
        gh = os.environ.get("GITHUB_STEP_SUMMARY")
        if gh:
            open(gh, "a").write("Untranslated keys: " + ", ".join(pending) + "\n")


if __name__ == "__main__":
    main()
