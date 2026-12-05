// A bad `arrow` on `annotate()` fails under its own scope, not the scope of the
// geom behind it.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: annotate: arrow

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#annotate("segment", x: 0, y: 0, xend: 1, yend: 1, arrow: 3)
