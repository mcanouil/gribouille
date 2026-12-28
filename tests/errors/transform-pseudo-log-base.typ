// `transform-pseudo-log()` rejects a `base` of 1 or less.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: transform-pseudo-log: base must be in (1, float.inf); got 1

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#transform-pseudo-log(base: 1)
