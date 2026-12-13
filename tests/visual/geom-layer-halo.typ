// Visual: `with-halo` draws a casing in the paper colour (white on the grey
// panel) under each line and each label. Where the two lines cross, the line
// on top shows a gap on both sides; the labels stay readable over the dense
// grid of points; the segment gets its own casing, with a custom paint and
// width.

#import "../../lib.typ": (
  aes, geom-line, geom-point, geom-segment, geom-text, plot, theme-grey,
  with-halo,
)

#let grid = range(0, 11).map(i => range(0, 7).map(j => (x: i, y: j))).flatten()
#let lines = range(0, 11).map(i => (
  (x: i, y: 1 + i * 0.5, g: "up"),
  (x: i, y: 6 - i * 0.5, g: "down"),
)).flatten()
#let labs = (
  (x: 2, y: 5, lab: "readable"),
  (x: 8, y: 2, lab: "labels"),
)

#plot(
  mapping: aes(x: "x", y: "y"),
  layers: (
    geom-point(data: grid, size: 4pt, colour: gray),
    with-halo(
      geom-line(data: lines, mapping: aes(colour: "g"), stroke: 2pt),
      width: 1.5pt,
    ),
    with-halo(
      geom-segment(
        data: ((x: 0, y: 3, xend: 10, yend: 3.2),),
        mapping: aes(xend: "xend", yend: "yend"),
        stroke: 1pt,
      ),
      colour: yellow,
      width: 2pt,
    ),
    with-halo(geom-text(data: labs, mapping: aes(label: "lab"), size: 14pt)),
  ),
  theme: theme-grey(),
  width: 10cm,
  height: 6cm,
)
