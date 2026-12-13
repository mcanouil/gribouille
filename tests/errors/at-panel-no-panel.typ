// A dictionary filter of `at-panel()` matches no panel.
//
// The layer would draw nowhere and hide the typo, so the facet partition
// rejects the filter. A function predicate may select no panel.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: at-panel: the filter (g: "aa") selects no panel

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1, g: "a"), (x: 2, y: 2, g: "b")),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(), at-panel(geom-hline(yintercept: 2), (g: "aa"))),
  facet: facet-wrap("g"),
)
