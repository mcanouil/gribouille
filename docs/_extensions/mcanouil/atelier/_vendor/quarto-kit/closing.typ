// Typst closing
// The closing of a document, as the Lua glue stores it with `closing.typst`:
// a closing section at the end of the body, or a closing page with the
// closing, the contact of each author, the rights and the colophon.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// The closing of the document: a dictionary of title, content, links,
// copyright, licence, contacts and labels, or none.
#let kit-closing-data = state("kit-closing-data", none)

// Settings of kit-closing-page().
// - contacts: the contact of each author with an email or an ORCID.
// - rights: the copyright and the licence.
// - colophon: the colophon, with the fonts.
// - fonts: font families that the colophon names.
// - level: level of the closing heading; PDF/UA-1 needs level 1 when the
//   document has no heading before it.
// - rule: "plain", "gilded" or none, the rule at the top of the closing.
// - labels, authors, document-rights: the labels (see kit-closing-data), the
//   authors (from `authors.typst`) and the copyright and licence lines of the
//   document, for a page with no closing data; with no labels, that page
//   shows no contacts, rights or colophon.
#let kit-closing-defaults = (
  contacts: true,
  rights: true,
  colophon: true,
  fonts: (),
  level: 1,
  rule: "plain",
  labels: (:),
  authors: (),
  document-rights: none,
)

// Answer the title, the content and the links of the closing.
// - data: see kit-closing-data.
// - level: level of the heading.
#let kit-closing-head(data, level: 1) = {
  heading(level: level, numbering: none, outlined: false, data.title)
  if data.content != none {
    data.content
  }
  if data.links.len() > 0 {
    list(..data.links)
  }
}

// Answer the copyright and the licence, one on each line, or none.
// - data: see kit-closing-data.
#let kit-closing-rights(data) = {
  let lines = (data.copyright, data.licence).filter(it => it != none)
  if lines.len() > 0 { lines.join(linebreak()) }
}

// Answer the closing section, at the end of the body, for a document with
// no closing page.
// - data: see kit-closing-data, or none for no closing.
#let kit-closing-section(data) = {
  if data == none { return }
  block(above: 2em, {
    kit-rule(30%)
    kit-closing-head(data)
    let rights = kit-closing-rights(data)
    if rights != none { block(above: 1em, text(fill: kit-paint("muted"), rights)) }
  })
}

// Answer the closing page: the closing, the contact of each author, the
// copyright and the licence, and the colophon.
// - data: see kit-closing-data, or none.
// - settings: see kit-closing-defaults.
#let kit-closing-page(data, settings: (:)) = {
  let settings = kit-closing-defaults + settings
  let labels = if data != none { data.labels } else { settings.labels }
  let shown = data != none or labels.len() > 0
  let part(key, content) = block(above: 1.6em, {
    block(below: 0.6em, kit-kicker(labels.at(key, default: key)))
    content
  })
  pagebreak(weak: true)
  v(1fr)
  assert(settings.rule in ("plain", "gilded", none), message: "kit-closing-page: rule must be \"plain\", \"gilded\" or none.")
  if settings.rule == "plain" { kit-rule(30%) } else if settings.rule == "gilded" { kit-gilded(30%) }
  if data != none { kit-closing-head(data, level: settings.level) }
  let contacts = if data != none { data.contacts } else if shown {
    settings.authors.filter(it => it.email != none or it.orcid != none)
  } else { () }
  if settings.contacts and contacts.len() > 0 {
    part("contact", stack(spacing: 0.6em, ..contacts.map(it => {
      let parts = (text(weight: "bold", it.name),)
      if it.email != none { parts.push(link("mailto:" + it.email, it.email)) }
      if it.orcid != none { parts.push([#kit-orcid-badge(it.orcid) #it.orcid]) }
      parts.join(h(0.8em))
    })))
  }
  let rights = if data != none { kit-closing-rights(data) } else if shown { settings.document-rights }
  if settings.rights and rights != none {
    part("licence", rights)
  }
  if settings.colophon and shown {
    part("colophon", {
      labels.at("typeset", default: "")
      let fonts = settings.fonts.dedup()
      if fonts.len() > 0 {
        linebreak()
        [#labels.at("fonts", default: ""): #fonts.join(", ").]
      }
    })
  }
}

// Answer the closing page of the document, with its closing data and the
// closing labels of `kit-label`, which the template of the extension defines.
// - rights: the copyright and the licence of the document, or none for each.
// - settings: see kit-closing-defaults; each key wins.
#let kit-closing-document(rights: (), settings: (:)) = {
  let labels = (:)
  for key in ("contact", "licence", "colophon", "typeset", "fonts") {
    labels.insert(key, kit-label("kit-closing-" + key))
  }
  let lines = rights.filter(it => it != none)
  let defaults = (labels: labels, document-rights: if lines.len() > 0 { lines.join(linebreak()) })
  context kit-closing-page(kit-closing-data.final(), settings: defaults + settings)
}
