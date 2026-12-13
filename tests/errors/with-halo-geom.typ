// `with-halo()` gets a geom that draws no casing.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: with-halo: does not support geom-point

#import "/lib.typ": *

#with-halo(geom-point())
