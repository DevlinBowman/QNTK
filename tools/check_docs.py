"""Check relative Markdown links against this checkout without following external URLs."""
import re
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
LIBRARIES = ("strata", "forma", "porta", "memoria")


def sources():
    yield from ROOT.glob("*.md")
    for name in (*LIBRARIES, "docs", "current", "examples", "tests/integration"):
        for page in (ROOT / name).rglob("*.md"):
            if not any(p.startswith("build") for p in page.relative_to(ROOT).parts[:-1]):
                yield page


def issues(page):
    for number, line in enumerate(page.read_text().splitlines(), 1):
        for destination in re.findall(r"\]\(([^)\s]+)\)", line):
            link = urlsplit(destination)
            if link.scheme or not link.path:
                continue
            path = Path(unquote(link.path))
            target = (page.parent / path).resolve()
            if path.is_absolute() or ROOT not in (target, *target.parents) or not target.exists():
                yield f"{page.relative_to(ROOT)}:{number} missing {destination}"


if __name__ == "__main__":
    pages = sorted(sources())
    problems = [issue for page in pages for issue in issues(page)]
    if problems:
        raise SystemExit("\n".join(problems))
    print(f"Local documentation paths checked across {len(pages)} Markdown files.")
