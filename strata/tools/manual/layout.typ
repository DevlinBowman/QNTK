// Present the public guides as a single linked manual with print-friendly source paths.
#set document(title: "Strata — Documentation & Authoring Handbook")
#let ink = rgb("132e40")
#let teal = rgb("007573")
#let muted = rgb("496578")
#let fine = rgb("c6d9d9")
#let display = ("Avenir Next", "Libertinus Serif")
#let mono = ("Menlo", "DejaVu Sans Mono")
#set text(font: ("Helvetica Neue", "Libertinus Serif"), size: 10.4pt, fill: ink, lang: "en")
#set page(paper: "us-letter", margin: (x: 53pt, y: 56pt))
#let cover = {
  set page(fill: rgb("f6f6f0"), margin: 0pt)
  place(top + left, dx: 53pt, dy: 60pt, block(width: 506pt)[
    #set par(spacing: 0pt, leading: 10pt)
    #text(font: display, fill: teal, size: 10pt, weight: "bold")[GAME ENGINE #h(1fr) USER GUIDE]
    #v(9pt)
    #line(length: 100%, stroke: .6pt + teal)
    #v(26pt)
    #text(font: display, weight: "bold", size: 84pt)[Strata]
    #v(16pt)
    #text(font: display, weight: "medium", size: 23pt)[Documentation & Authoring Handbook]
  ])
  for i in range(32) {
    let points = range(0, 619, step: 4).map(x => {
      let y = 456 - 0.17*x - 45*calc.sin(x*0.013rad + 0.45rad) + 12*i
      (x*1pt, y*1pt)
    })
    let fill = if i < 14 { color.mix((rgb("a6d2ca"),14-i),(teal,i)) }
      else { color.mix((teal,31-i),(ink,i - 14)) }
    place(top + left, polygon(..points, (620pt,800pt), (0pt,800pt), fill: fill, stroke: .22pt + white))
  }
  pagebreak()
}
#cover
#let group = state("group", "")
#let section(name) = {
  pagebreak(weak: true)
  group.update(name)
}
#let source(path, body) = {
  body
  if path.ends-with(".md") {
    footnote[See #raw(path) in the Strata project.]
  } else {
    [ #text(fill: muted, size: 8pt)[(#path.replace("/", "/\u{200b}"))]]
  }
}
#set page(header: context {
  let chapters = query(heading.where(level: 1)).filter(h => h.location().page() == here().page())
  let current = if chapters.len() == 0 { group.get() } else { group.at(chapters.first().location()) }
  text(size: 9pt, fill: teal, weight: "bold")[#current #h(1fr) #link(<contents>)[Contents]]
  v(-4pt)
  line(length: 100%, stroke: .45pt + fine)
}, footer: context {
  line(length: 100%, stroke: .45pt + fine)
  text(size: 8.5pt, fill: muted)[Strata  /  Documentation & Authoring Handbook #h(1fr) #counter(page).display()]
})
#set par(leading: .6em, spacing: .85em)
#show link: set text(fill: teal)
#show heading: set text(font: display, weight: "bold")
#show heading.where(level: 1): set text(size: 24pt)
#show heading.where(level: 1): set block(above: 27pt, below: 13pt)
#show heading.where(level: 2): set text(size: 15pt, fill: teal)
#show heading.where(level: 3): set text(size: 12pt)
#show raw: set text(font: mono)
#show raw.where(block: false): set text(fill: rgb("215268"))
#show raw.where(block: true): it => {
  let longest = calc.max(..it.text.split("\n").map(s => s.len()), 1)
  let size = calc.min(9pt, 774pt / longest)
  block(width: 100%, inset: 10pt, fill: rgb("eff5f5"), radius: 3pt, breakable: false)[
    #set par(leading: .44em)
    #set text(size: size)
    #it
  ]
}
#show quote.where(block: true): it => block(inset: 10pt, stroke: (left: 2pt + teal), fill: rgb("f3f7f6"), it.body)
#show table: set text(size: 9.4pt)
#show table: set par(leading: .46em)
#set table(inset: 5.5pt, stroke: .4pt + fine,
  fill: (_, y) => if y == 0 { rgb("d8ece9") } else if calc.even(y) { rgb("f5f8f9") })
#show table.cell.where(y: 0): set text(weight: "bold", fill: ink)
#group.update("Strata")
#text(font: display, size: 27pt, weight: "bold")[Contents] <contents>
#context {
  set text(size: 11pt)
  let prior = ""
  for head in query(heading.where(level: 1)) {
    let here = head.location()
    let current = group.at(here)
    if current != prior {
      v(9pt)
      text(font: display, size: 12.5pt, weight: "bold", fill: teal, current)
      v(7pt)
      prior = current
    }
    block(width: 100%, above: 0pt, below: 8pt, link(here)[#head.body #h(1fr) #counter(page).at(here).first()])
  }
}

#v(1fr)
#line(length: 100%, stroke: .5pt + fine)
#text(fill: muted, size: 9.4pt)[Select a chapter or a teal link to navigate. Source paths start at the Strata project directory. The handbook uses a worked example. You can use the reference chapters independently.]
