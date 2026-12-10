// An unknown `after-stat` column on a channel the stat also publishes fails
// with the list of the stat's outputs.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: after-stat[y]
// expect: is not in the outputs of stat 'bin'

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: range(20).map(i => (x: i)),
  mapping: aes(x: "x"),
  layers: (geom-histogram(mapping: aes(y: after-stat("bogus"))),),
)
