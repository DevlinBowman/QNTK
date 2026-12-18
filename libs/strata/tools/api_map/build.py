"""Build the offline map and printable field guide from the same handbook tasks."""
from html import escape
from catalog import HERE, OUT, ROLES, HEADER, features, inventory


def entry(key, definition):
    signature, path, line = definition
    return (f'<a class="call" href="../{escape(path)}#L{line}" title="{escape(path)} · line {line}">'
            f'<code>{escape(signature)}</code><small>{escape(path)} · {line}</small></a>')


def task(item, calls):
    label, text, keys, test = item
    links = "".join(entry(k, calls[k]) for k in keys)
    names = " ".join(keys)
    return (f'<details class="item" data-names="{escape(names)}"><summary><strong>{escape(label)}</strong>'
            f'<span>{escape(text)}</span><code>{escape(names)}</code></summary>'
            f'<div class="inner">{links}<a href="../{test}">Worked case · {test}</a></div></details>')


def family(n, group, calls):
    title, summary, items = group
    rows = "".join(task(item, calls) for item in items)
    return (f'<section id="part{n}"><h2><b>{n:02}</b>{title}</h2>'
            f'<p>{escape(summary)}</p>{rows}</section>')


def directory(module, symbols):
    lines = "".join(entry(k, v) for k, v in symbols.items())
    return (f'<details class="module"><summary><strong>{ROLES[module]}</strong>'
            f'<code>{module}</code> <small>{len(symbols)} entries</small></summary>'
            f'<div class="inner">{lines}</div></details>')


def render(groups, modules):
    calls = {k: value for index in modules.values() for k, value in index.items()}
    assert len(calls) == sum(map(len, modules.values()))
    links = "".join(f'<a href="#part{i}"><b>{i:02}</b>{g[0]}</a>' for i,g in enumerate(groups,1))
    sections = "".join(family(i, g, calls) for i,g in enumerate(groups,1))
    catalog = "".join(directory(m, api) for m,api in modules.items())
    pieces = {"nav": links, "sections": sections, "catalog": catalog,
              "count": str(len(calls)), "capi": str(len(modules[HEADER])),
              "tasks": str(sum(len(group[2]) for group in groups)),
              "css": (HERE/"style.css").read_text(), "js": (HERE/"search.js").read_text()}
    html = (HERE/"page.html").read_text()
    for key, value in pieces.items():
        html = html.replace("{{"+key+"}}",value)
    assert "{{" not in html
    (OUT/"Strata-API.html").write_text(html)


if __name__ == "__main__":
    import sys
    api = inventory()
    sections = features(api)
    render(sections, api)
    if "--pdf" in sys.argv:
        from print_map import booklet
        booklet(sections, api)
