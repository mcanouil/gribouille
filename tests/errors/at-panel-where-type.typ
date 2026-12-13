// `at-panel()` gets a `where` that is neither a dictionary nor a function.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: at-panel: where must be a dictionary or a function
// expect: got "a"

#import "/lib.typ": *

#at-panel(geom-point(), "a")
