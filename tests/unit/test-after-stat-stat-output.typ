// An `after-stat` marker on a channel the stat also publishes (`y` for
// stat-density and stat-bin, `height` for stat-density-ridges) must survive
// the stat pass and resolve to the named column.

#import "/lib.typ": *
#import "/src/render/layer-prep.typ": _prepare-layer

#let d = (
  range(200).map(i => (g: "wide", x: calc.rem(i * 37, 100)))
    + range(50).map(i => (g: "narrow", x: 50 + calc.rem(i, 5) / 5))
)

#let ridges = _prepare-layer(
  geom-density-ridges(mapping: aes(height: after-stat("_scaled"))),
  aes(x: "x", y: "g"),
  d,
)
#assert.eq(ridges.mapping.height, "_scaled")
#for g in ("wide", "narrow") {
  let peak = calc.max(
    ..ridges.data.filter(r => r.g == g).map(r => r.at(ridges.mapping.height)),
  )
  assert.eq(peak, 1.0)
}

#for (geom, col) in ((geom-density, "_scaled"), (geom-histogram, "_density")) {
  let prep = _prepare-layer(
    geom(mapping: aes(y: after-stat(col))),
    aes(x: "x"),
    d,
  )
  assert.eq(prep.mapping.y, col)
}

after-stat on stat output channel tests passed.
