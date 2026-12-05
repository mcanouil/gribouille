// `position-stack()` rejects a `vjust` outside 0 to 1.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: position-stack: vjust
// expect: must be in [0, 1]

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#position-stack(vjust: 1.5)
