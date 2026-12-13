// `with-shadow()` gets a dictionary that is not a layer record.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: with-shadow: layers must be a layer or an array of layers

#import "/lib.typ": *

#with-shadow((x: 1))
