// A level belongs to one group, so naming it in two fails.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry every phrase below.
//
// expect: guide-legend: groups names the level "a" more than once

#import "/lib.typ": *

#set page(width: 10cm, height: 8cm, margin: 0pt)

#guide-legend(groups: (Early: ("a", "b"), Late: ("a",)))
