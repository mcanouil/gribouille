// `with-halo()` gets a geom that draws no casing.
//
// `tools/check-errors.sh` compiles this file, requires the compile to fail, and
// requires the `error:` line to carry the phrases below.
//
// expect: with-halo: only a layer that draws lines or text takes a halo

#import "/lib.typ": *

#with-halo(geom-point())
