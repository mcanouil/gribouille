// `scale-continuous()` rejects an unknown transform name.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: scale-continuous: transform must be one of
// expect: "pseudo-log"
// expect: got "symlog"
// expect: transform-custom

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#scales(x: scale-continuous(transform: "symlog"))
