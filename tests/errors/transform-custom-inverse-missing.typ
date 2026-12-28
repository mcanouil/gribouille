// `transform-custom()` needs both functions.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: transform-custom: inverse must be a function; got none

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#transform-custom(forward: x => x)
