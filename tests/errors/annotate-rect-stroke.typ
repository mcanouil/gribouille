// A bad `stroke` on `annotate()` fails under its own scope, not the scope of the
// geom behind it.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: annotate: stroke

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#annotate("rect", xmin: 0, xmax: 1, ymin: 0, ymax: 1, stroke: "1pt")
