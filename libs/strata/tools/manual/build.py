"""Build the standalone Strata manual from the public chapters, with links scoped to each page."""
import argparse
import json
import re
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DOCS = ROOT / "docs"
EXAMPLES = ROOT.parents[1] / "examples/strata"
SECTIONS = {
    "Preface": "authors-note",
    "Getting started": "README start concepts",
    "Authoring Handbook": "handbook/README handbook/map handbook/rules handbook/state handbook/turn handbook/loops "
                          "handbook/composition handbook/timing handbook/players "
                          "handbook/testing handbook/worksheet",
    "Writing rules": "rulebook symbols semantics prose targets standard examples",
    "Hosting a game": "lua players decisions native",
    "Reference": "api performance troubleshooting handbook/index",
}
PAGES = {
    (EXAMPLES / "README.md" if name == "examples" else DOCS / (name + ".md")): group
    for group, names in SECTIONS.items() for name in names.split()
    if name != "examples" or EXAMPLES.is_dir()
}


def tag(path, anchor=""):
    prefix = "examples" if path.parent == EXAMPLES else path.relative_to(DOCS).with_suffix("").as_posix().replace("/", "-")
    return "<" + prefix + ("-" + anchor if anchor else "") + ">"


def target(page, url):
    name, _, anchor = url.partition("#")
    dest = (page.parent / name).resolve() if name else page
    if dest in PAGES:
        return "#link(" + tag(dest, anchor) + ")"
    if dest.is_relative_to(EXAMPLES) and (not EXAMPLES.is_dir() or dest.is_file()):
        return "#source(" + json.dumps(dest.relative_to(ROOT.parents[1]).as_posix()) + ")"
    # A historical reference to a sibling sandbox project can be printed as
    # a source path even in a standalone copy of the Strata documentation.
    if not dest.is_relative_to(ROOT) and dest.is_relative_to(ROOT.parent):
        return "#source(" + json.dumps("../" + dest.relative_to(ROOT.parent).as_posix()) + ")"
    if not dest.is_relative_to(ROOT) or dest.is_relative_to(DOCS) or not dest.exists():
        raise ValueError(f"Unresolved manual link in {page}: {url}")
    return "#source(" + json.dumps(dest.relative_to(ROOT).as_posix()) + ")"


def chapter(page):
    text = page.read_text(encoding="utf-8")
    # Repository navigation is replaced with the running contents link in print.
    title, nav, body = text.split("\n\n", 2)
    if not nav.startswith("["):
        raise ValueError(f"Expected a navigation row in {page}")
    body = re.sub(r"\n---\n\n(?:←|\[Handbook\])[^\n]*→\s*$", "", body)
    markup = subprocess.run(
        ["pandoc", "--from=gfm", "--to=typst", "--wrap=none"],
        input=title+"\n\n"+body, text=True, check=True, capture_output=True,
    ).stdout
    markup = re.sub(r"^<([^>]+)>$", lambda m: tag(page, m[1]), markup, flags=re.M)
    markup = re.sub(r"^<[^>]+>$", tag(page), markup, count=1, flags=re.M)
    markup = re.sub(r"#link\(<([^>]+)>\)", lambda m: target(page, "#"+m[1]), markup)
    markup = re.sub(r'#link\("([^"]+)"\)', lambda m: target(page, m[1]), markup)
    # Pandoc encloses tables in unbreakable figures. Let long API tables span pages.
    markup = re.sub(r"#figure\(\s*align\(center\)\[(#table\(.*?)\]\s*, kind: table\s*\)",
                    r"\1", markup, flags=re.S)
    return markup.replace("columns: 2,", "columns: (34%, 66%),")


def build(output):
    layout = (HERE / "layout.typ").read_text(encoding="utf-8")
    chapters = []
    previous = None
    for path, group in PAGES.items():
        if group != previous:
            chapters.append(f'#section("{group}")')
            previous = group
        chapters.append(chapter(path))
    source = layout + "\n" + "\n".join(chapters)
    output.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["typst", "compile", "-", str(output)], input=source, text=True, check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="destination PDF")
    build(parser.parse_args().output)
