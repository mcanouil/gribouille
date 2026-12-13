// `at-panel()` gets a dictionary that is not a layer record.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: at-panel: layers must be a layer or an array of layers

#import "/lib.typ": *

#at-panel((x: 1), (g: "a"))
