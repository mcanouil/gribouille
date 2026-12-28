// Typst title block and cover
// The title block of the first page: logo, kicker, title, rule, subtitle,
// authors, mark legends, dates and DOI, abstract and keywords. The cover
// shows the title block on a page of its own.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

// Settings of kit-title-block(), each one described there.
#let kit-title-defaults = (
  kicker: none,
  photos: true,
  grid: true,
  legends: true,
  orcid-link: true,
  doi: true,
  keywords: "chips",
  abstract: "frame",
  rule: "plain",
  title-size: 2em,
  title-fill: auto,
  terminal: false,
  motif-room: none,
  abstract-in-block: true,
  labels: none,
  marks: true,
  places: true,
  lines: false,
  orcid-alt: none,
  radius: 4pt,
  frame: 1pt,
  rule-above: auto,
  terminal-fill: auto,
)

// Settings of kit-cover(), each one described there.
#let kit-cover-defaults = (ground: "flat", motif: none, logo: none, terminal: false, bottom: 0.5fr)

// The letter spacing of every kicker; a template can update it once.
#let kit-kicker-tracking = state("kit-kicker-tracking", 0.1em)

// Answer a short upper-case line above a title or a group.
// - content: the text.
// - fill: the colour, or auto for the accent text colour.
#let kit-kicker(content, fill: auto) = context text(
  size: 0.75em,
  weight: "bold",
  tracking: kit-kicker-tracking.get(),
  fill: if fill == auto { kit-paint("accent-text") } else { fill },
  upper(content),
)

// Answer a part of the title block, kept clear of the corner motif: on page
// 1, while it starts above the bottom of the motif, it is as wide as the text
// less the width of the motif.
// - room: none, a dictionary with `width` (width of the motif beside the
//   text) and `bottom` (distance from the top of the page to the bottom of
//   the motif), or a function that takes the part and answers it kept clear
//   of the motif.
// - below: space under the part.
// - content: the part.
// - above: space over the part, or auto.
#let kit-beside-motif(room, below, content, above: auto) = {
  let spacing = if above == auto { (below: below) } else { (above: above, below: below) }
  if type(room) == function { return block(..spacing, room(content)) }
  context {
    let position = here().position()
    let narrow = room != none and position.page == 1 and position.y < room.bottom
    block(width: if narrow { 100% - room.width } else { 100% }, ..spacing, content)
  }
}

// Answer the prompt or cursor of the terminal decoration, as an artefact.
// - mark: the text of the mark.
// - fill: the colour, or auto for the accent text colour.
#let kit-terminal-mark(mark, fill: auto) = pdf.artifact(text(fill: if fill == auto { kit-paint("accent-text") } else { fill }, mark))

// Answer the abstract and the keywords.
// - meta: the document, see kit-title-block().
// - settings: `abstract` ("frame" or "plain") and `keywords` ("chips",
//   "line" or none), see kit-title-block().
#let kit-abstract(meta, settings: (:)) = {
  let settings = kit-title-defaults + settings
  assert(settings.abstract in ("frame", "plain"), message: "kit-abstract: abstract must be \"frame\" or \"plain\".")
  assert(settings.keywords in ("chips", "line", none), message: "kit-abstract: keywords must be \"chips\", \"line\" or none.")
  let abstract = meta.at("abstract", default: none)
  let keywords = meta.at("keywords", default: ())
  if abstract != none {
    if settings.abstract == "frame" {
      block(
        width: 100%,
        above: 1.2em,
        below: 1.5em,
        inset: 1em,
        radius: settings.radius,
        stroke: settings.frame + kit-paint("line"),
        {
          kit-kicker(kit-label("kit-abstract"))
          parbreak()
          abstract
        },
      )
    } else {
      block(width: 100%, above: 1.2em, below: 1em, fill: kit-paint("tint"), stroke: (left: 2pt + kit-paint("accent")), inset: 0.8em, {
        text(weight: "bold", kit-label("kit-abstract"))
        parbreak()
        abstract
      })
    }
  }
  if keywords.len() > 0 and settings.keywords == "chips" {
    block(below: 1em, {
      kit-kicker(kit-label("kit-keywords"), fill: kit-paint("muted"))
      linebreak()
      keywords
        .map(keyword => box(
          inset: (x: 0.5em, y: 0.3em),
          outset: (y: 0.1em),
          radius: settings.radius,
          stroke: settings.frame + kit-paint("line"),
          keyword,
        ))
        .join(h(0.4em))
    })
  } else if keywords.len() > 0 and settings.keywords == "line" {
    block(below: 1em, text(size: 0.85em, fill: kit-paint("muted"))[*#kit-label("kit-keywords"):* #keywords.join[, ]])
  }
}

// Answer the title block.
// - meta: the document, a dictionary with any of `title`, `subtitle`,
//   `date`, `date-modified`, `duration`, `doi` (string), `abstract`,
//   `keywords` (array), `authors` (array, see kit-author-grid()), `logo`
//   (content) and `font` (font of the title and the subtitle).
// - settings:
//   - kicker: text above the title, or none.
//   - photos, grid, orcid-link, marks, places, lines, orcid-alt: passed to
//     kit-author-grid().
//   - legends: the legend lines of the corresponding, equal and deceased
//     marks.
//   - doi: the DOI line.
//   - keywords: "chips", "line" or none.
//   - abstract: "frame" or "plain".
//   - rule: "plain", "gilded" or none, the rule under the title.
//   - title-size: size of the title.
//   - title-fill: colour of the title, or auto for the text colour.
//   - terminal: a prompt before the title and a cursor after it.
//   - motif-room: room kept for the corner motif, see kit-beside-motif().
//   - abstract-in-block: the abstract and keywords end the block.
//   - labels: none for the date and DOI as muted lines, or a dictionary of
//     `authors`, `date`, `modified`, `doi` and `duration` labels: each
//     group then shows under its label as a kicker, the authors first, then
//     the date, the modified date, the DOI and the duration side by side.
//   - radius, frame: corner radius and stroke width of the abstract frame
//     and the keyword chips.
//   - rule-above: space over the rule, or auto.
//   - terminal-fill: colour of the terminal prompt and cursor, or auto.
#let kit-title-block(meta, settings: (:)) = {
  let settings = kit-title-defaults + settings
  assert(settings.rule in ("plain", "gilded", none), message: "kit-title-block: rule must be \"plain\", \"gilded\" or none.")
  let room = settings.motif-room
  let part(below, content, above: auto) = kit-beside-motif(room, below, content, above: above)
  let labels = settings.labels
  // A stack sets the space under the label, because a value that is a block,
  // such as the author grid, would add the space between paragraphs.
  let group(label, value) = {
    if label == none or label == [] or label == "" { return value }
    context stack(spacing: par.leading, kit-kicker(label, fill: kit-paint("muted")), value)
  }
  let font = meta.at("font", default: none)
  let in-font(content) = if font != none { text(font: font, content) } else { content }
  let logo = meta.at("logo", default: none)
  if logo != none {
    part(1.2em, logo)
  }
  if settings.kicker != none {
    part(0.6em, kit-kicker(settings.kicker))
  }
  let title = meta.at("title", default: none)
  if title != none {
    let fill = if settings.title-fill == auto { (:) } else { (fill: settings.title-fill) }
    // Typst ends a text block at the baseline by default, so a letter such as "y" would reach into the
    // gap above the rule: end the block at the descenders instead.
    part(0.5em, text(size: settings.title-size, weight: "bold", bottom-edge: "descender", ..fill, {
      if settings.terminal { kit-terminal-mark([\$$ ], fill: settings.terminal-fill) }
      in-font(title)
      if settings.terminal { kit-terminal-mark("█", fill: settings.terminal-fill) }
    }))
  }
  if settings.rule == "plain" {
    part(0.9em, kit-rule(30%), above: settings.rule-above)
  } else if settings.rule == "gilded" {
    part(0.9em, kit-gilded(45%), above: settings.rule-above)
  }
  let subtitle = meta.at("subtitle", default: none)
  if subtitle != none {
    part(1.2em, text(size: 1.2em, fill: kit-paint("muted"), in-font(subtitle)))
  }
  let authors = meta.at("authors", default: ())
  if authors.len() > 0 {
    let grid = kit-author-grid(authors, (photos: settings.photos, grid: settings.grid, orcid-link: settings.orcid-link, marks: settings.marks, places: settings.places, lines: settings.lines, orcid-alt: settings.orcid-alt))
    part(0.8em, if labels == none { grid } else { group(labels.at("authors", default: none), grid) })
    if settings.legends {
      let legends = kit-author-legends(authors)
      if legends != none { part(0.8em, text(size: 0.85em, fill: kit-paint("muted"), legends)) }
    }
  }
  let date = meta.at("date", default: none)
  let doi = meta.at("doi", default: none)
  if labels == none {
    let lines = ()
    if date != none {
      lines.push(date)
    }
    if settings.doi and doi != none {
      lines.push([#kit-label("kit-doi"): #link("https://doi.org/" + doi, doi)])
    }
    if lines.len() > 0 {
      part(1em, text(size: 0.85em, fill: kit-paint("muted"), lines.join(linebreak())))
    }
  } else {
    let groups = ()
    if date != none {
      groups.push(group(labels.at("date", default: none), date))
    }
    let modified = meta.at("date-modified", default: none)
    if modified != none {
      groups.push(group(labels.at("modified", default: none), modified))
    }
    if settings.doi and doi != none {
      groups.push(group(labels.at("doi", default: kit-label("kit-doi")), link("https://doi.org/" + doi, doi)))
    }
    let duration = meta.at("duration", default: none)
    if duration != none {
      groups.push(group(labels.at("duration", default: none), duration))
    }
    if groups.len() > 0 {
      part(1em, grid(columns: groups.len(), column-gutter: 2.5em, ..groups), above: if authors.len() > 0 { 1.2em } else { auto })
    }
  }
  if settings.abstract-in-block {
    kit-abstract(meta, settings: settings)
  }
}

// Answer the cover page: the title block in the lower half of a page of its
// own, with no header. The page footer shows `meta.rights` only.
// - meta: the document, see kit-title-block(), with `rights` (content or
//   none).
// - settings:
//   - ground: "flat" for the page colour, "ground" for the ground gradient.
//   - motif: content drawn in the page background, such as a kit-motif()
//     call, or none.
//   - logo: content shown above the title in place of `meta.logo`, or none.
//   - terminal: the terminal decoration on the title.
//   - bottom: space below the title block; the space above it is 1fr.
// - title-settings: settings of kit-title-block(); the abstract is left out.
#let kit-cover(meta, settings: (:), title-settings: (:)) = {
  let settings = kit-cover-defaults + settings
  assert(settings.ground in ("flat", "ground"), message: "kit-cover: ground must be \"flat\" or \"ground\".")
  let ground = settings.ground == "ground"
  let background = {
    if ground {
      pdf.artifact(place(top + left, rect(
        width: 100%,
        height: 100%,
        stroke: none,
        fill: gradient.linear(kit-paint("ground-1"), kit-paint("ground-2"), angle: 45deg),
      )))
    }
    settings.motif
  }
  let rights = meta.at("rights", default: none)
  kit-page-surface("cover", footer: if rights != none { align(center, rights) }, background: background)
  let meta = meta
  if settings.logo != none { meta.insert("logo", settings.logo) }
  v(1fr)
  {
    set text(fill: kit-paint("on-ground-text")) if ground
    kit-title-block(
      meta,
      settings: (title-size: 2.6em, title-fill: if ground { kit-paint("on-ground-title") } else { auto })
        + title-settings
        + (terminal: settings.terminal, abstract-in-block: false, motif-room: none),
    )
  }
  v(settings.bottom)
  pagebreak()
}
