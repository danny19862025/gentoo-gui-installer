"""Build the translated pages from docs/index.html and translations/*.txt.

Run from the repository root after changing either: python tools/build_translations.py
Commands, links and the checksum always come from the English page.
"""
import html
import json
import re
from collections import Counter
from pathlib import Path

DOCS = Path("docs")
LANGUAGES = {
    "es": "Español", "fr": "Français", "de": "Deutsch", "pt": "Português (Brasil)",
    "fa": "فارسی", "ar": "العربية", "zh": "简体中文",
}
RIGHT_TO_LEFT = {"fa", "ar"}
LANGUAGE_TAGS = {"pt": "pt-BR"}
# Google Fonts has no design for these scripts here and is blocked in some countries.
WITHOUT_GOOGLE_FONTS = {"fa", "ar", "zh"}
TEXT = re.compile(r'<(\w+)([^>]*?) data-t="([^"]+)"([^>]*)>(.*?)</\1>', re.S)
UI_BLOCK = re.compile(r'(<script type="application/json" id="ui-text">\n)(.*?)(\n  </script>)', re.S)


def read_translation(path):
    entries = {}
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        key, separator, value = line.partition(" | ")
        if not separator or key in entries:
            raise SystemExit(f"{path}:{number}: expected a new 'key | text' entry")
        entries[key] = value.strip()
    return entries


def translate_ui(node, take, prefix="ui"):
    if isinstance(node, dict):
        return {name: translate_ui(value, take, f"{prefix}.{name}") for name, value in node.items()}
    if isinstance(node, list):
        return [translate_ui(value, take, f"{prefix}.{index}") for index, value in enumerate(node, 1)]
    return take(prefix)


def build(page, language, name):
    entries = read_translation(Path("translations") / f"{language}.txt")
    used = set()

    def take(key):
        if key not in entries:
            raise SystemExit(f"{language}: missing translation for {key}")
        used.add(key)
        return entries[key]

    def translate_text(match):
        tag, before, key, after, english = match.groups()
        text = take(key)
        links = re.findall(r"<a [^>]*>", english)
        if text.count("<a>") != len(links):
            raise SystemExit(f"{language}: {key} needs {len(links)} links")
        for link in links:
            text = text.replace("<a>", link, 1)
        codes = [Counter(re.findall(r"<code>.*?</code>", version)) for version in (english, text)]
        if codes[0] != codes[1]:
            raise SystemExit(f"{language}: {key} changes a command or file name")
        return f"<{tag}{before}{after}>{text}</{tag}>"

    def translate_attribute(match):
        attribute, key = match[2].split(":")
        value = html.escape(take(key))
        tag = match[1] + match[3]
        return re.sub(rf'(\s{attribute}=")[^"]*"', lambda found: f'{found[1]}{value}"', tag)

    page = TEXT.sub(translate_text, page)
    page = re.sub(r'(<[^>]*?) data-ta="([^"]+)"([^>]*>)', translate_attribute, page)
    page = UI_BLOCK.sub(
        lambda match: match[1] + json.dumps(translate_ui(json.loads(match[2]), take), ensure_ascii=False, indent=1) + match[3],
        page,
    )
    if used != entries.keys():
        raise SystemExit(f"{language}: unknown keys {sorted(entries.keys() - used)}")

    if language in WITHOUT_GOOGLE_FONTS:
        page = re.sub(r' *<link [^>]*https://fonts\.[^>]*>\n', "", page)
    page = page.replace(' aria-current="true">English', ">English")
    tag = LANGUAGE_TAGS.get(language, language)
    page = page.replace(f'hreflang="{tag}">{name}', f'hreflang="{tag}" aria-current="true">{name}')
    page = page.replace('<span class="lang-name">English', f'<span class="lang-name">{name}')
    page = re.sub(r'(<link rel="canonical" href="[^"]+)"', rf'\1{language}/"', page)
    page = re.sub(r'(property="og:url" content="[^"]+)"', rf'\1{language}/"', page)
    page = re.sub(r'(src|href)="(?!https?:|#)(?:\./)?([^"]*)"', r'\1="../\2"', page)
    direction = ' dir="rtl"' if language in RIGHT_TO_LEFT else ""
    return page.replace('<html lang="en">', f'<html lang="{tag}"{direction}>')


def main():
    english = (DOCS / "index.html").read_text(encoding="utf-8")
    for language, name in LANGUAGES.items():
        target = DOCS / language / "index.html"
        target.parent.mkdir(exist_ok=True)
        target.write_text(build(english, language, name), encoding="utf-8", newline="\n")
        print("built", target)


if __name__ == "__main__":
    main()
