// `at-panel()` gets a dictionary key that is not a facet variable.
//
// A silent no-match would draw nothing and hide the typo, so the panel draw
// rejects the key and names the facet variables.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: at-panel: facet variable must be one of
// expect: got "h"

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1, g: "a"), (x: 2, y: 2, g: "b")),
  mapping: aes(x: "x", y: "y"),
  layers: (at-panel(geom-point(), (h: "a")),),
  facet: facet-wrap("g"),
)
