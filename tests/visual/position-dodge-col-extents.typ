// Dodged columns on a continuous x axis pad the axis to their outer edges,
// and every bar is drawn whole.
//
// Each panel has bars at x = 1, 2, and 3, two groups per x, and no x
// expansion. In the top row and bottom left, the outer edge of the first and
// last bars sits on the panel border. Top left: default dodge. Top right: `position-dodge(width: 0.5)`,
// so the slot centres span half of each gap while each bar keeps its share
// of `width: 0.9`, and the two bars of one x overlap, as in ggplot2.
// Bottom left: per-row widths 0.3 and 0.7, which fill the whole gap. Bottom
// right: per-row widths 0.2 and 0.3 on a reversed x axis, which pack from
// the right edge of each gap. The left bar at x = 3 touches the border, and
// the axis keeps the same reach on the right.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0.2cm)

#let rows(widths) = (
  range(1, 4)
    .map(i => (
      (x: i, y: i + 1, g: "a", width: widths.at(0)),
      (x: i, y: 4 - i, g: "b", width: widths.at(1)),
    ))
    .join()
)

#let chart(data, position, transform: "identity") = plot(
  data: data,
  mapping: aes(x: "x", y: "y", fill: "g"),
  layers: (geom-col(position: position),),
  scales: scales(x: scale-continuous(expand: none, transform: transform)),
  guides: guides(fill: none),
  width: 6cm,
  height: 4.5cm,
)

#grid(
  columns: 2,
  column-gutter: 0.5cm,
  row-gutter: 0.5cm,
  chart(rows((0.9, 0.9)), "dodge"),
  chart(rows((0.9, 0.9)), position-dodge(width: 0.5)),
  chart(rows((0.3, 0.7)), "dodge"),
  chart(rows((0.2, 0.3)), "dodge", transform: "reverse"),
)
