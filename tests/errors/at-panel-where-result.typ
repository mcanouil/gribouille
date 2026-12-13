// The function given to `at-panel()` returns a value that is not a boolean.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: at-panel: where result must be a boolean
// expect: got "a"

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1, g: "a"), (x: 2, y: 2, g: "b")),
  mapping: aes(x: "x", y: "y"),
  layers: (at-panel(geom-point(), p => p.g),),
  facet: facet-wrap("g"),
)
