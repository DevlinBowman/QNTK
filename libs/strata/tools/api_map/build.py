"""Build the offline map and printable field guide from the same handbook tasks."""
from html import escape
from standard import names, sections as standard_sections
from catalog import HERE, OUT, ROLES, HEADER, features, inventory


def entry(key, definition, direct):
    signature, path, line = definition
    label = escape(signature)
    if key in direct:
        call = direct[key]
        label = f"Std.{call.name}{escape(signature[len(key):])}<br>Std.{call.scope}.{call.name}"
        if call.name != call.path:
            label += f" · Std.{escape(call.path)}"
        if not key.startswith("S."):
            label += f" · {escape(key)}"
    return (f'<a class="call" href="../{escape(path)}#L{line}" title="{escape(path)} · line {line}">'
            f'<code>{label}</code><small>{escape(path)} · {line}</small></a>')


def task(item, calls, direct):
    label, text, keys, test = item
    links = "".join(entry(k, calls[k], direct) for k in keys)
    names = " ".join("Std." + direct[k].name if k in direct else k for k in keys)
    return (f'<details class="item" data-names="{escape(names)}"><summary><strong>{escape(label)}</strong>'
            f'<span>{escape(text)}</span><code>{escape(names)}</code></summary>'
            f'<div class="inner">{links}<a href="../{test}">Worked case · {test}</a></div></details>')


def family(n, group, calls, direct):
    title, summary, items = group
    rows = "".join(task(item, calls, direct) for item in items)
    return (f'<section id="part{n}"><h2><b>{n:02}</b>{title}</h2>'
            f'<p>{escape(summary)}</p>{rows}</section>')


def standard_directory(calls, direct):
    groups = []
    for scope, purpose, keys in standard_sections(direct):
        lines = "".join(entry(k, calls[k], direct) for k in keys)
        groups.append(f'<details class="module"><summary><strong>Std.{scope}</strong> '
                      f'<small>{len(keys)} entries</small><span>{escape(purpose)}</span></summary>'
                      f'<div class="inner">{lines}</div></details>')
    return "".join(groups)


def directory(module, symbols, direct):
    lines = "".join(entry(k, v, direct) for k, v in symbols.items())
    return (f'<details class="module"><summary><strong>{ROLES[module]}</strong>'
            f'<code>{module}</code> <small>{len(symbols)} entries</small></summary>'
            f'<div class="inner">{lines}</div></details>')


def render(groups, modules):
    direct = names(modules)
    calls = {k: value for index in modules.values() for k, value in index.items()}
    assert len(calls) == sum(map(len, modules.values()))
    links = "".join(f'<a href="#part{i}"><b>{i:02}</b>{g[0]}</a>' for i,g in enumerate(groups,1))
    sections = "".join(family(i, g, calls, direct) for i,g in enumerate(groups,1))
    catalog = "".join(directory(m, api, direct) for m,api in modules.items() if not m.startswith("lua.standard"))
    catalog = standard_directory(calls, direct) + catalog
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
