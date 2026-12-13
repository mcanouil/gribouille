// `plot()` gets an array of layers nested inside `layers`, as `at-panel()`
// returns for an array input, without the `..` spread.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: plot: a layers entry is an array of layers
// expect: Spread it into `layers:` with `..`.

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: 1, y: 1, g: "a"), (x: 2, y: 2, g: "b")),
  mapping: aes(x: "x", y: "y"),
  layers: (at-panel((geom-point(), geom-hline(yintercept: 1)), (g: "a")),),
  facet: facet-wrap("g"),
)
