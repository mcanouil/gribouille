// stat-parcoords() rejects a plot that names fewer than two variables.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: stat-parcoords: vars must be an array of at least two column names

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((a: 1, b: 2),),
  layers: (geom-path(stat: stat-parcoords(vars: ("a",))),),
  width: 8cm,
  height: 5cm,
)
