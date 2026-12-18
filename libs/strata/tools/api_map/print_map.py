"""Lay out a linked desk reference using the handbook's type hierarchy and palette."""
from reportlab.pdfgen.canvas import Canvas
from reportlab.lib.utils import simpleSplit
from reportlab.lib.colors import HexColor
from catalog import OUT, HEADER

INK, TEAL, MUTED = "#132e40", "#007573", "#496578"
LINE, WASH, PAPER = "#c6d9d9", "#eff5f5", "#f6f6f0"


def text(c, x, y, value, size=11, color=INK, font="Helvetica", right=False):
    c.setFillColor(HexColor(color))
    c.setFont(font, size)
    draw = c.drawRightString if right else c.drawString
    draw(x, y, value)


def wrap(c, x, y, body, width=514, size=11, leading=15, color=INK, font="Helvetica"):
    for row in simpleSplit(body, font, size, width):
        text(c, x, y, row, size, color, font)
        y -= leading
    return y


def rule(c, y, color=LINE):
    c.setStrokeColor(HexColor(color))
    c.setLineWidth(.6)
    c.line(46, y, 566, y)


def band(c, y, h, color):
    c.setFillColor(HexColor(color))
    c.rect(46, y, 520, h, stroke=0, fill=1)


def frame(c, page, title, count):
    c.bookmarkPage(str(page))
    c.addOutlineEntry(title, str(page))
    text(c, 46, 750, "STRATA   /   AUTHORING HANDBOOK", 9, TEAL, "Helvetica-Bold")
    text(c, 565, 750, "API MAP     /     15 DEC 2026", 9, TEAL, "Helvetica-Bold", True)
    rule(c, 739, TEAL)
    rule(c, 49)
    text(c, 46, 32, "Strata    /    Experimental API", 9, MUTED)
    if page > 1:
        text(c, 306, 32, "Back to map", 9, TEAL, "Helvetica-Bold")
        c.linkAbsolute("", "1", (300, 26, 378, 45), thickness=0)
    text(c, 566, 32, f"{page:02}    /    {count:02}", 9, MUTED, right=True)


def overview(c, groups, modules):
    frame(c, 1, "API map", len(groups)+1)
    text(c, 46, 681, "API map", 48, INK, "Helvetica-Bold")
    n = sum(len(rows) for _, _, rows in groups)
    text(c, 48, 654, f"{n} authoring and gameplay tasks   /   Select a section to jump to its examples.", 12, MUTED)
    for i,(key,body) in enumerate([
        ("Game rulebook", "Choose the meaning of a Move, who may act and what failure costs."),
        ("Standard mechanics", "Compose clocks, selections, payments, responses and settlement."),
        ("Native kernel", "Execute admitted rules, preserve identity, suspend and record changes."),
    ]):
        y = 603 - i*37
        band(c, y-12, 35, [PAPER,WASH,INK][i])
        text(c, 58, y, key, 10.5, TEAL if i < 2 else "#ffffff", "Helvetica-Bold")
        text(c, 193, y, body, 10.4, INK if i < 2 else "#ffffff")
    text(c, 46, 484, "Find a task", 18, INK, "Helvetica-Bold")
    text(c, 566, 484, "PAGE", 9, TEAL, "Helvetica-Bold", True)
    for i,(title, _, rows) in enumerate(groups):
        y = 452 - 42*i
        rule(c, y+17)
        text(c, 46, y, title, 11.5, TEAL, "Helvetica-Bold")
        text(c, 46, y-14, "    /    ".join(r[0] for r in rows[:3]), 9.6, MUTED)
        text(c, 566, y-5, f"{i+2:02}", 12, TEAL, "Helvetica-Bold", True)
        c.linkAbsolute("", str(i+2), (46, y-20, 566, y+17), thickness=0)
    rule(c, 174)
    text(c, 46, 150, "How to read the map", 13, INK, "Helvetica-Bold")
    lua = sum(len(v) for k,v in modules.items() if k!=HEADER)
    wrap(c, 46, 130, f"The searchable edition indexes {lua} Strata Lua calls and {len(modules[HEADER])} C declarations. "
         "Counts include aliases. Each task below gives a starting point and a test path relative to Strata. "
         "A test exercises a particular case. Stage definitions are fixed at setup.")
    text(c, 46, 66, "Search signatures in Strata-API.html     /     Follow the worked rules in Strata-Handbook.pdf", 10, TEAL)
    c.showPage()


def section(c, page, group, count):
    title, summary, rows = group
    frame(c, page, title, count)
    text(c, 46, 691, title, 29, INK, "Helvetica-Bold")
    assert wrap(c, 46, 666, summary, size=11, color=MUTED) >= 612
    for i,(label, description, calls, test) in enumerate(rows):
        y = 597 - 83*i
        rule(c, y+17)
        text(c, 46, y, f"{i+1:02}", 9, TEAL, "Helvetica-Bold")
        text(c, 72, y, label, 13, INK, "Helvetica-Bold")
        bottom = wrap(c, 72, y-16, description, 488, size=10.5, leading=13)
        assert bottom >= y-43, label
        signature = "   ".join(calls)
        assert c.stringWidth(signature, "Courier-Bold", 9.1) <= 490, signature
        text(c, 72, y-46, signature, 9.1, TEAL, "Courier-Bold")
        text(c, 72, y-59, test, 8.8, MUTED)
    band(c, 61, 44, WASH)
    legend = "S   lua.standard      /      a   lua.author      /      Engine   lua.strata      /      s   running session"
    sub = "D   definition     /     R   rulebook     /     C   content     (under lua.standard)      /      bind   lua.viewer"
    text(c, 57, 88, legend, 9.4, INK, "Helvetica-Bold")
    text(c, 57, 73, sub, 9.1, MUTED)
    c.showPage()


def booklet(groups, modules):
    c = Canvas(str(OUT/"Strata-API.pdf"), pagesize=(612,792), invariant=True)
    c.setTitle("Strata | API map")
    c.setAuthor("Strata")
    overview(c, groups, modules)
    for page, group in enumerate(groups, 2):
        section(c, page, group, len(groups)+1)
    c.save()
