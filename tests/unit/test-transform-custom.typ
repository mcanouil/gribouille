// Custom `(forward, inverse)` transforms and the named asinh and pseudo-log
// transforms, from the constructor to the trained scale and its breaks.

#import "../../lib.typ": (
  aes, coord-transform, geom-point, plot, scale-continuous, scales,
  transform-custom, transform-pseudo-log,
)
#import "../../src/render/axis-format.typ": _axis-breaks
#import "../../src/render/prestat.typ": _preprocess-data
#import "../../src/scale/train.typ": (
  map-axis-data, train, transform-fwd, transform-inv,
)
#import "../../src/scale/transform.typ": resolve-transform
#import "../../src/utils/pretty.typ": pretty-symlog

#let close(a, b) = calc.abs(a - b) <= 1e-9 * calc.max(1.0, calc.abs(b))

#let layer = (
  kind: "layer",
  name: "point",
  mapping: none,
  data: none,
  params: (:),
  stat: "identity",
  position: "identity",
  inherit-aes: true,
)
#let train-x(values, scale) = {
  let spec = _preprocess-data((
    data: values.map(v => (x: v, y: 1)),
    mapping: aes(x: "x", y: "y"),
    layers: (layer,),
    scales: scales(x: scale),
  ))
  train(
    scales: spec.scales,
    layers: spec.layers,
    mapping: spec.mapping,
    data: spec.data,
  ).x
}

// The formulas of `scales::transform_asinh()` and `transform_pseudo_log()`.
#let asinh = resolve-transform("asinh")
#assert(close(transform-fwd(asinh, 1.0), 0.881373587019543))
#let pseudo = resolve-transform("pseudo-log")
#assert(close(transform-fwd(pseudo, 1000.0), 3.0000004342942646))
#assert.eq(transform-fwd(pseudo, 0.0), 0.0)
#assert(close(transform-fwd(pseudo, -50.0), -transform-fwd(pseudo, 50.0)))

// Every named transform round-trips across zero and over many decades.
#for t in (asinh, pseudo, transform-pseudo-log(sigma: 0.01, base: 2)) {
  for v in (-1e8, -3.0, -1e-3, 0.0, 1e-3, 7.0, 1e8) {
    assert(close(transform-inv(t, transform-fwd(t, v)), v))
  }
}

// The keywords this change did not add still resolve to themselves.
#for name in ("identity", "reverse", "log10", "sqrt") {
  assert.eq(resolve-transform(name), name)
}

// A custom pair warps the rows before the statistics, and inverts back.
#let cube-root = transform-custom(
  forward: x => if x < 0 { -calc.root(-x, 3) } else { calc.root(x, 3) },
  inverse: x => x * x * x,
)
#let trained = train-x((-8, 0, 27), scale-continuous(transform: cube-root))
#assert.eq(trained.pre-transformed, true)
#assert(close(trained.domain.at(0), -2.0))
#assert(close(trained.domain.at(1), 3.0))
#assert(close(map-axis-data(trained, 0, (0.0, 10.0)), 4.0))

// Limits are in data units, and an unpinned side keeps its trained bound.
#let limited = train-x(
  (-8, 0, 27),
  scale-continuous(transform: cube-root, limits: (auto, 64)),
)
#assert(close(limited.domain.at(0), -2.0))
#assert(close(limited.domain.at(1), 4.0))

// Whole numbers after the warp do not force whole breaks in data units.
#let reciprocal = transform-custom(forward: x => -1 / x, inverse: x => -1 / x)
#let fractions = _axis-breaks(train-x(
  (0.25, 0.5, 1),
  scale-continuous(transform: reciprocal),
))
#assert(fractions.any(b => b != calc.round(b)))

// Symlog breaks: zero, then signed powers, thinned as the span grows.
#assert.eq(
  pretty-symlog(-1000, 1000),
  (-1000.0, -100.0, -10.0, 0.0, 10.0, 100.0, 1000.0),
)
#assert.eq(pretty-symlog(-5, 50), (-1.0, 0.0, 1.0, 10.0))
#assert(pretty-symlog(-1e9, 1e9).len() <= 9)
// One side of zero reads as a log axis, mirrored when negative.
#assert.eq(pretty-symlog(10, 1000), (10.0, 100.0, 1000.0))
#assert.eq(pretty-symlog(-1000, -10), (-1000.0, -100.0, -10.0))
// A base sets the powers.
#assert(
  pretty-symlog(-16, 16, base: 2).all(b => (
    b in (-16.0, -8.0, -4.0, -2.0, -1.0, 0.0, 1.0, 2.0, 4.0, 8.0, 16.0)
  )),
)
// Within the near-linear part, or on an empty span, linear breaks take over.
#assert.eq(pretty-symlog(-3, 3), none)
#assert.eq(pretty-symlog(2, 2), none)

// The axis falls back to linear breaks there, rather than drawing none.
#assert(
  _axis-breaks(train-x((-3, 3), scale-continuous(transform: "asinh"))).len()
    >= 3,
)
#assert.eq(
  _axis-breaks(train-x(
    (-1000, 1000),
    scale-continuous(transform: "pseudo-log"),
  )),
  (-1000.0, -100.0, -10.0, 0.0, 10.0, 100.0, 1000.0),
)

// `coord-transform()` takes the same values and renders. An infinite position
// still sits on the panel edge.
#plot(
  data: ((x: -8, y: -1000), (x: 0, y: 0), (x: float.inf, y: 1000)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  scales: scales(x: scale-continuous(transform: cube-root)),
  coord: coord-transform(y: "pseudo-log"),
  width: 8cm,
  height: 5cm,
)
#plot(
  data: ((x: -8, y: -1000), (x: 0, y: 0), (x: 27, y: 1000)),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-point(),),
  coord: coord-transform(x: cube-root, y: transform-pseudo-log(sigma: 10)),
  width: 8cm,
  height: 5cm,
)

transform-custom tests passed.
