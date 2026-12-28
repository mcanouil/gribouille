// `transform-pseudo-log()` rejects a `sigma` that is not positive.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: transform-pseudo-log: sigma must be in (0, float.inf); got 0

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#transform-pseudo-log(sigma: 0)
