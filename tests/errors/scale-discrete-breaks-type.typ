// A discrete position scale fails when its `breaks` carry a number in place of
// a level name.
//
// `scales()` runs the check when it binds the scale (`check-breaks` in
// src/scale/arguments.typ). `tools/check-errors.sh` compiles this file,
// requires the compile to fail, and requires the `error:` line to carry the
// phrase below.
//
// expect: an array of level names as strings

#import "/lib.typ": aes, geom-point, plot, scale-discrete, scales

#set page(width: 10cm, height: 8cm, margin: 0pt)

#plot(
  data: ((x: "a", y: 1), (x: "b", y: 2)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  scales: scales(x: scale-discrete(breaks: (1, 2))),
)
