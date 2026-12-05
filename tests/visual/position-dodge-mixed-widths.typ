// Dodged columns with mixed per-row widths pack each x by their own widths.
//
// Each panel has bars at x = 1, 2, and 3 with per-row widths 0.3 and 0.7. The
// four panels are identical: the dodge `width` (0.5, 0.9, 1.5) and the geom
// `width` (0.5 under the `"dodge"` string) have no effect, so the bars of one
// x touch with the padding between them and never reach into the next x.
// Each error bar is 0.4 of its column, centred on it, whatever the dodge
// `width`.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.2cm)

#let data = (
  range(1, 4)
    .map(i => (
      (x: i, y: 2, lo: 1.5, hi: 2.5, g: "a", width: 0.3),
      (x: i, y: 3, lo: 2.5, hi: 3.5, g: "b", width: 0.7),
    ))
    .join()
)

#let chart(position, title, width: 0.9) = plot(
  data: data,
  mapping: aes(x: "x", y: "y", fill: "g"),
  layers: (
    geom-col(position: position, width: width),
    geom-errorbar(
      mapping: aes(ymin: "lo", ymax: "hi", group: "g"),
      position: position,
      width: 0.4,
    ),
  ),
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
  chart(position-dodge(width: 0.5), "dodge width 0.5"),
  chart(position-dodge(width: 0.9), "dodge width 0.9"),

  chart(position-dodge(width: 1.5), "dodge width 1.5"),
  chart("dodge", "\"dodge\", geom width 0.5", width: 0.5),
)
