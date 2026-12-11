// Smoke render: an infinite position sits on the panel edge and trains
// nothing.
//
// Left: a grey band from the left edge to x = 1.5 spans the full panel
// height, and the y axis runs from 1 to 3, as the points alone give. Right: a
// ribbon from the points up to the top edge, on a y axis from 1 to 3. Below:
// on a discrete x, a grey band spans the whole panel behind three bars.
// Bottom right: on a log10 x, a band spans the panel width between y = 1 and
// y = 2, and a vertical line sits on the right edge.

#import "../../lib.typ": *

#set page(width: auto, height: auto, margin: 0cm)

#let d = (
  (x: 1, y: 1, top: float.inf),
  (x: 2, y: 3, top: float.inf),
  (
    x: 3,
    y: 2,
    top: float.inf,
  ),
)

#grid(
  columns: 2,
  gutter: 0.5cm,
  plot(
    data: d,
    mapping: aes(x: "x", y: "y"),
    layers: (
      annotate(
        "rect",
        xmin: -float.inf,
        xmax: 1.5,
        ymin: -float.inf,
        ymax: float.inf,
        alpha: 0.3,
      ),
      geom-point(),
    ),
    width: 6cm,
    height: 4cm,
  ),
  plot(
    data: d,
    mapping: aes(x: "x", y: "y"),
    layers: (geom-ribbon(mapping: aes(ymin: "y", ymax: "top")), geom-point()),
    width: 6cm,
    height: 4cm,
  ),

  plot(
    data: ((k: "a", n: 2), (k: "b", n: 4), (k: "c", n: 3)),
    mapping: aes(x: "k", y: "n"),
    layers: (
      annotate(
        "rect",
        xmin: -float.inf,
        xmax: float.inf,
        ymin: 1,
        ymax: 2,
        alpha: 0.3,
      ),
      geom-col(),
    ),
    width: 6cm,
    height: 4cm,
  ),
  plot(
    data: ((x: 1, y: 1), (x: 100, y: 3)),
    mapping: aes(x: "x", y: "y"),
    layers: (
      annotate(
        "rect",
        xmin: -float.inf,
        xmax: float.inf,
        ymin: 1,
        ymax: 2,
        alpha: 0.3,
      ),
      geom-vline(xintercept: float.inf),
      geom-point(),
    ),
    scales: scales(x: scale-continuous(transform: "log10")),
    width: 6cm,
    height: 4cm,
  ),
)
