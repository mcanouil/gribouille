// Typst authors
// The display of the authors that the Lua glue writes with `authors.typst`:
// the ORCID badge, one author, the authors as a grid or as one line with
// numbered affiliations, and the legend of the corresponding, equal and
// deceased marks. A photo with no alt text and a mark that only repeats a
// legend line are artefacts.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Path data of the ORCID disc and glyph, in a 32 by 32 view box.
#let kit-orcid-disc = "M32 16c0 8.837-7.163 16-16 16-8.838 0-16-7.163-16-16C0 7.162 7.162 0 16 0c8.837 0 16 7.162 16 16Z"
#let kit-orcid-glyph = "M18.813 9.637h-5.45v13.9h5.474c4.555 0 7.35-3.378 7.35-6.95 0-1.635-.562-3.372-1.77-4.704-1.215-1.336-3.065-2.246-5.605-2.246ZM18.6 21.3h-2.813v-9.425H18.5c1.823 0 3.12.552 3.96 1.4.842.849 1.252 2.021 1.252 3.312 0 .784-.239 1.967-.993 2.948-.745.969-2.01 1.765-4.119 1.765ZM8.363 9.675v13.887h2.425V9.675H8.363ZM9.575 8.65c.84 0 1.513-.689 1.513-1.513 0-.823-.673-1.512-1.513-1.512-.838 0-1.512.674-1.512 1.513 0 .823.672 1.512 1.512 1.512Z"

// Settings of kit-author() and kit-author-grid().
// - photos: show the photo of each author.
// - grid: authors side by side, each with its email, affiliations and note;
//   false gives one line of names with numbered affiliations below.
// - orcid-link: the ORCID badge links to the record.
// - marks: show the corresponding, equal and deceased marks: true for their
//   signs, "text" for their labels on a line of their own (grid only), false
//   for none.
// - places: each affiliation line shows the department, the city and the
//   country after the name; false shows the name only.
// - lines: with grid false, one line for each author in place of one line
//   of names.
// - orcid-alt: alternative text of the ORCID badge, where "{name}" stands
//   for the name of the author, or none for "ORCID <id>".
#let kit-author-defaults = (photos: true, grid: true, orcid-link: true, marks: true, places: true, lines: false, orcid-alt: none)

// Answer an ORCID badge: a disc with the glyph.
// - id: the ORCID identifier.
// - link: link the badge to the ORCID record.
// - fg: colour of the disc, auto for the accent text colour.
// - bg: colour of the glyph, auto for the page colour.
// - alt: alternative text, or auto for "ORCID <id>".
#let kit-orcid-badge(id, link: true, fg: auto, bg: auto, alt: auto) = {
  let fg = if fg == auto { kit-paint("accent-text") } else { fg }
  let bg = if bg == auto { kit-paint("paper") } else { bg }
  let svg = (
    "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 32 32\">",
    "<path fill=\"" + fg.to-hex() + "\" d=\"" + kit-orcid-disc + "\"/>",
    "<path fill=\"" + bg.to-hex() + "\" fill-rule=\"evenodd\" d=\"" + kit-orcid-glyph + "\"/>",
    "</svg>",
  ).join()
  let badge = box(height: 0.8em, baseline: 0.1em, image(bytes(svg), format: "svg", alt: if alt == auto { "ORCID " + id } else { alt }))
  if link { std.link("https://orcid.org/" + id, badge) } else { badge }
}

// Answer the envelope mark of the corresponding author.
// - alt: alternative text, or none for an artefact beside a text that says the
//   same.
#let kit-envelope-mark(alt: none) = {
  let svg = (
    "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 18 12.4' fill='none' stroke='" + kit-paint("ink").to-hex() + "'>"
      + "<rect x='0.5' y='0.5' width='17' height='11.4' rx='1'/><path d='M0.5 0.5 9 7.7 17.5 0.5'/></svg>"
  )
  let picture = box(height: 0.62em, baseline: 0.05em, image(bytes(svg), format: "svg", alt: alt))
  if alt == none { pdf.artifact(picture) } else { picture }
}

// Answer the visible sign of a mark: `corresponding`, `equal` or `deceased`.
// - alt: alternative text of the envelope, or none for an artefact.
#let kit-author-sign(mark, alt: none) = if mark == "corresponding" { kit-envelope-mark(alt: alt) } else if mark == "equal" { [\*] } else { sym.dagger }

// Answer the round photo of an author; with no alt text it is an artefact.
// - photo: dictionary with data (bytes), format and alt.
#let kit-author-photo(photo) = {
  let picture = box(
    width: 1.8em,
    height: 1.8em,
    radius: 50%,
    clip: true,
    baseline: 0.55em,
    image(photo.data, format: photo.format, width: 100%, height: 100%, fit: "cover", alt: photo.alt),
  )
  if photo.alt == none { pdf.artifact(picture) } else { picture }
}

// Answer one affiliation as one line: name, department, city and country. The
// name links to the URL of the affiliation.
// - places: false for the name only.
#let kit-affiliation-line(affiliation, places: true) = {
  let name = if affiliation.url != none { link(affiliation.url, affiliation.name) } else { affiliation.name }
  if not places { return name }
  (name, affiliation.department, affiliation.city, affiliation.country).filter(it => it != none).join(", ")
}

// Answer one author.
// - author: dictionary from `authors.typst`: name, orcid, email, url,
//   degrees, note, photo, affiliations, marks and roles.
// - settings: see kit-author-defaults.
#let kit-author(author, settings) = {
  let settings = kit-author-defaults + settings
  let muted(content) = text(size: 0.85em, fill: kit-paint("muted"), content)
  let name = text(weight: "bold", if author.url != none { link(author.url, author.name) } else { author.name })
  let marked = ("corresponding", "equal", "deceased").filter(mark => author.marks.at(mark) != none)
  let marks = if settings.marks == true { marked.map(mark => kit-author-sign(mark, alt: author.marks.at(mark))) } else { () }
  let mark-text = if settings.marks == "text" and marked.len() > 0 { muted(marked.map(mark => author.marks.at(mark)).join(", ")) }
  let orcid-alt = if settings.orcid-alt == none { auto } else { settings.orcid-alt.replace("{name}", author.name) }
  let orcid = if author.orcid != none { kit-orcid-badge(author.orcid, link: settings.orcid-link, alt: orcid-alt) }
  if not settings.grid {
    let numbers = author.affiliations.map(it => str(it.number)).dedup()
    let parts = (
      name,
      if author.degrees != none { text(size: 0.8em, fill: kit-paint("muted"), author.degrees) },
      if numbers.len() > 0 { super(numbers.join(",")) },
      ..marks,
      orcid,
    )
    return parts.filter(part => part != none).join(h(0.25em))
  }
  let head = {
    if settings.photos and author.photo != none {
      kit-author-photo(author.photo)
      h(0.4em)
    }
    name
    if author.degrees != none {
      [, ]
      text(size: 0.85em, style: "italic", fill: kit-paint("muted"), author.degrees)
    }
    for mark in marks {
      h(0.2em)
      mark
    }
    if orcid != none {
      h(0.4em)
      orcid
      h(0.2em)
      muted(author.orcid)
    }
  }
  let lines = (
    head,
    if author.email != none { muted(link("mailto:" + author.email, author.email)) },
    mark-text,
    ..author.affiliations.map(it => muted(kit-affiliation-line(it, places: settings.places))),
    if author.note != none { muted(author.note) },
  )
  stack(spacing: 0.3em, ..lines.filter(line => line != none))
}

// Answer the authors: side by side, up to three in a row, or as one line of
// names, or one line for each author, with the numbered affiliations below.
// - authors: array of author dictionaries from `authors.typst`.
// - settings: see kit-author-defaults.
#let kit-author-grid(authors, settings) = {
  let settings = kit-author-defaults + settings
  if authors.len() == 0 { return none }
  if settings.grid {
    return grid(
      columns: (1fr,) * calc.min(authors.len(), 3),
      align: top + start,
      column-gutter: 1.5em,
      row-gutter: 0.9em,
      ..authors.map(it => kit-author(it, settings)),
    )
  }
  let seen = (:)
  for author in authors {
    for affiliation in author.affiliations {
      seen.insert(str(affiliation.number), kit-affiliation-line(affiliation, places: settings.places))
    }
  }
  let names = authors.map(it => kit-author(it, settings))
  stack(
    spacing: 0.6em,
    if settings.lines { stack(spacing: 0.4em, ..names) } else { names.join(", ") },
    if seen.len() > 0 {
      text(size: 0.85em, fill: kit-paint("muted"), seen.pairs().map(((number, line)) => [#super(number) #line]).join(linebreak()))
    },
  )
}

// Answer the legend lines of the marks that the authors use, one line for
// each mark, with the email of the first corresponding author; none when no
// author has a mark.
// - authors: array of author dictionaries from `authors.typst`; a mark is its
//   label when the author has it.
#let kit-author-legends(authors) = {
  let legends = ()
  for mark in ("corresponding", "equal", "deceased") {
    let marked = authors.filter(author => author.marks.at(mark) != none)
    if marked.len() > 0 {
      let line = [#kit-author-sign(mark)#h(0.3em)#marked.first().marks.at(mark)]
      if mark == "corresponding" {
        let email = marked.map(it => it.email).filter(it => it != none)
        if email.len() > 0 { line += [: #link("mailto:" + email.first(), email.first())] }
      }
      legends.push(line)
    }
  }
  if legends.len() > 0 { legends.join(linebreak()) }
}
