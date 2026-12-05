// Dodged columns with mixed per-row widths pack each x by their own widths.
//
// Each panel has bars at x = 1, 2, and 3 with per-row widths 0.3 and 0.7. The
// four panels are identical: the dodge `width` (0.5, 0.9, 1.5) and the geom
// `width` (0.5 under the `"dodge"` string) have no effect, so the bars of one
// x touch with the padding between them and never reach into the next x.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.2cm)

#let data = (
  range(1, 4)
    .map(i => (
      (x: i, y: 2, g: "a", width: 0.3),
      (x: i, y: 3, g: "b", width: 0.7),
    ))
    .join()
)

#let chart(layer, title) = plot(
  data: data,
  mapping: aes(x: "x", y: "y", fill: "g"),
  layers: (layer,),
  scales: scales(x: scale-continuous(breaks: (1, 2, 3))),
  guides: guides(fill: none),
  labels: labels(title: title),
  width: 6cm,
  height: 4cm,
)

#grid(
  columns: 2,
  column-gutter: 0.5cm,
  row-gutter: 0.5cm,
  chart(geom-col(position: position-dodge(width: 0.5)), "dodge width 0.5"),
  chart(geom-col(position: position-dodge(width: 0.9)), "dodge width 0.9"),

  chart(geom-col(position: position-dodge(width: 1.5)), "dodge width 1.5"),
  chart(geom-col(position: "dodge", width: 0.5), "\"dodge\", geom width 0.5"),
)
