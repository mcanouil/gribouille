// `guide-legend(groups:)` partitions the keys of a discrete legend into blocks,
// each under its own subtitle.

#import "../../lib.typ": (
  aes, element-blank, element-text, geom-point, guide-legend, guides, plot,
  scale-discrete, scales, theme, theme-sub-legend,
)
#import "../../src/render/legend.typ": can-merge-cross-panel, guides-for
#import "../../src/scale/train.typ": train
#import "../../src/theme/defaults.typ": merge-theme

#let d = (
  ("a", "b", "c", "d")
    .enumerate()
    .map(((i, g)) => (x: i, y: i, g: g, n: i + 1, z: i * 1.5))
)

#let all-guides(
  guide,
  column: "g",
  labels: auto,
  limits: (:),
  shape: none,
  th: none,
) = {
  let mapping = if shape == none { aes(x: "x", y: "y", fill: column) } else {
    aes(x: "x", y: "y", fill: column, shape: column)
  }
  let bound = if shape == none { guides(fill: guide) } else {
    guides(fill: guide, shape: shape)
  }
  let spec = plot(
    data: d,
    mapping: mapping,
    layers: (geom-point(),),
    scales: if column == "z" { scales() } else {
      scales(fill: scale-discrete(labels: labels, ..limits))
    },
    guides: bound,
    as-spec: true,
  )
  let trained = train(
    scales: spec.scales,
    layers: spec.layers,
    mapping: spec.mapping,
    data: spec.data,
  )
  guides-for(spec, trained, theme: merge-theme(th))
}

#let first-guide(..args) = all-guides(..args).at(0)

// The stack as `(subtitle or none, key labels)` pairs, read off the parts the
// legend draws.
#let blocks-of(g) = {
  let out = ()
  let subtitle = none
  for part in g.stack.node.children {
    if part.name == "title" and part.role == "subtitle" {
      subtitle = part.body
    } else if part.name == "keys" {
      out.push((subtitle, part.entries.map(e => e.label)))
      subtitle = none
    }
  }
  out
}

#let two = (Late: ("d", "c"), Early: ("a", "b"))

#context {
  // Blocks follow the dictionary; the keys of a block follow the scale.
  assert.eq(
    blocks-of(first-guide(guide-legend(groups: two))),
    (("Late", ("c", "d")), ("Early", ("a", "b"))),
  )

  // `reverse` turns the keys inside each block and leaves the blocks in place.
  assert.eq(
    blocks-of(first-guide(guide-legend(groups: two, reverse: true))),
    (("Late", ("d", "c")), ("Early", ("b", "a"))),
  )

  // An array of labels stays with its levels through the partition.
  let labels = ("A", "B", "C", "D")
  assert.eq(
    blocks-of(first-guide(guide-legend(groups: two), labels: labels)),
    (("Late", ("C", "D")), ("Early", ("A", "B"))),
  )
  assert.eq(
    blocks-of(
      first-guide(guide-legend(groups: two, reverse: true), labels: labels),
    ),
    (("Late", ("D", "C")), ("Early", ("B", "A"))),
  )
}

#context {
  // A level that no group names leads, with no subtitle.
  assert.eq(
    blocks-of(first-guide(guide-legend(groups: (Rest: ("b", "c", "d"))))),
    ((none, ("a",)), ("Rest", ("b", "c", "d"))),
  )

  // A level the scale lacks is ignored, and a group left empty goes with its
  // subtitle.
  assert.eq(
    blocks-of(
      first-guide(guide-legend(groups: two), limits: (limits: ("a", "b"))),
    ),
    (("Early", ("a", "b")),),
  )
  let plain = first-guide(guide-legend())
  assert.eq(blocks-of(plain), ((none, ("a", "b", "c", "d")),))
  let unmatched = first-guide(guide-legend(groups: (Gone: ("z",))))
  assert.eq(blocks-of(unmatched), blocks-of(plain))
  assert.eq(unmatched.height, plain.height)
  assert.eq(unmatched.width, plain.width)

  // A numeric level matches its number or its text.
  assert.eq(
    blocks-of(
      first-guide(
        guide-legend(groups: (Low: (1, "2"), High: (3, 4))),
        column: "n",
      ),
    ),
    (("Low", ("1", "2")), ("High", ("3", "4"))),
  )
}

#context {
  let plain = first-guide(guide-legend())
  let grouped = first-guide(guide-legend(groups: two))
  assert(grouped.height > plain.height)

  // A subtitle wider than its keys widens the guide.
  let long = "A subtitle much wider than any key of its block"
  let wide = first-guide(guide-legend(groups: ((long): ("a", "b"))))
  assert(wide.width > grouped.width)

  // `nrow` and `ncolumn` lay out each block on its own.
  let columns = first-guide(guide-legend(groups: two, ncolumn: 2))
  let shapes = columns
    .stack
    .node
    .children
    .filter(p => p.name == "keys")
    .map(p => p.shape)
  assert.eq(shapes, ((rows: 1, cols: 2), (rows: 1, cols: 2)))
}

#context {
  // `legend-subtitle` inherits `legend-title` and has its own overrides.
  let guide = guide-legend(groups: two)
  let base = first-guide(guide)
  let inherited = first-guide(
    guide,
    th: theme(legend-title: element-text(size: 20pt)),
  )
  let own = first-guide(
    guide,
    th: theme-sub-legend(subtitle: element-text(size: 20pt)),
  )
  assert(own.height > base.height)
  assert(inherited.height > own.height)

  let blank = first-guide(
    guide,
    th: theme(legend-subtitle: element-blank()),
  )
  assert(blank.height < base.height)
}

#context {
  // Guides merge within a plot only when their groups agree.
  let guide = guide-legend(groups: two)
  assert.eq(all-guides(guide, shape: guide).len(), 1)
  assert.eq(all-guides(guide, shape: guide-legend()).len(), 2)

  // The same holds across the panels of a composition.
  let grouped = first-guide(guide)
  assert(can-merge-cross-panel(grouped, first-guide(guide)))
  assert(not can-merge-cross-panel(grouped, first-guide(guide-legend())))
}

#context {
  // A continuous legend has no levels to group.
  let bar = first-guide(guide-legend(groups: two), column: "z")
  assert.eq(bar.kind, "colourbar")
  assert.eq(
    bar.height,
    first-guide(guide-legend(), column: "z").height,
  )
}
