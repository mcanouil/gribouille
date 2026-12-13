// Smoke render: stat-rle turns runs of a value into full-height rects.
//
// Left: a wave with the stretches above 0.3 shaded (keep: true), centre
// aligned so each band meets the half-way point between samples. Right: runs
// of a season name filled by value, starting at each run's first x.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#let wave = range(1, 25).map(i => {
  let y = calc.sin(i * 0.6)
  (x: i, y: y, high: y > 0.3)
})
#let seasons = range(1, 13).map(i => (
  x: i,
  season: ("winter", "spring", "summer", "autumn").at(calc.quo(i - 1, 3)),
  temp: 10 + 8 * calc.sin(i * 0.52),
))

#grid(
  columns: 2,
  gutter: 0.5cm,
  plot(
    data: wave,
    mapping: aes(x: "x"),
    layers: (
      geom-rect(
        mapping: aes(label: "high"),
        stat: stat-rle(keep: true),
        fill: rgb("#fdb863"),
        alpha: 0.5,
      ),
      geom-line(mapping: aes(y: "y")),
    ),
    width: 8cm,
    height: 5cm,
  ),
  plot(
    data: seasons,
    mapping: aes(x: "x", label: "season"),
    layers: (
      geom-rect(
        mapping: aes(fill: after-stat("_value")),
        stat: stat-rle(align: "start"),
        alpha: 0.6,
      ),
      geom-line(mapping: aes(y: "temp")),
    ),
    width: 8cm,
    height: 5cm,
  ),
)
