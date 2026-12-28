// A group of one level needs a trailing comma to be an array.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: guide-legend: groups.Early must be

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#guide-legend(groups: (Early: ("a")))
