// stat-parcoords() rejects a variable that is not a column of the data.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: stat-parcoords: vars maps to unknown column "lenght"

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((len: 1, wid: 2),),
  layers: (geom-path(stat: stat-parcoords(vars: ("lenght", "wid"))),),
  width: 8cm,
  height: 5cm,
)
