// A nanoplot column under coord-flip: stacked horizontal bars over one
// category, with the axis below the cells on the shared value domain.
#import "../../lib.typ": *
#import "@preview/keisen:0.2.0" as keisen

#set page(width: auto, height: auto, margin: 0.4cm)
#set text(size: 7pt)

#let shares(a, b) = (
  (who: "all", kind: "yes", share: a),
  (who: "all", kind: "no", share: b),
)
#let rows = (
  (name: "A", cells: shares(30, 50)),
  (name: "B", cells: shares(60, 20)),
)

#keisen.display-table(
  rows,
  keisen.table-stub(rowname: "name"),
  keisen.format-nanoplot(
    "cells",
    plot: nanoplot(
      mapping: aes(x: "who", y: "share", fill: "kind"),
      layers: (geom-col(position: "stack"),),
      coord: coord-flip(),
      domain-field: "share",
    ),
    width: 5cm,
    height: 0.6cm,
    domain: (0, 100),
  ),
)
