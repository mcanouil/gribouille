// `stat-ecdf()` pads each group with `(-inf, 0)` and `(inf, 1)` by default,
// so the curve starts on the baseline and ends at one; `pad: false` drops the
// two rows. Infinite positions do not train a scale and map to the panel edges.

#import "/lib.typ": *
#import "/src/stat/ecdf.typ" as ecdf
#import "/src/scale/train.typ": map-axis

#let d = ((x: 1, w: 2), (x: 2, w: 1), (x: 3, w: 1))
#let m = (x: "x", weight: "w")
#let on = stat-ecdf().params

#let padded = ecdf.apply(d, m, params: on).data
#assert.eq(padded.first(), (x: -float.inf, y: 0.0))
#assert.eq(padded.last(), (x: float.inf, y: 1.0))
#assert.eq(padded.slice(1, -1).map(r => r.y), (0.5, 0.75, 1.0))

#let bare = ecdf.apply(d, m, params: stat-ecdf(pad: false).params).data
#assert.eq(bare.map(r => r.x), (1.0, 2.0, 3.0))

#let zero = (
  ecdf
    .apply(
      ((x: 0, w: 0),) + d,
      m,
      params: on,
    )
    .data
)
#assert.eq(zero.slice(0, 2), ((x: -float.inf, y: 0.0), (x: 0.0, y: 0.0)))

#assert.eq(ecdf.apply((), m, params: on).data, ())

#let trained = (type: "continuous", domain: (0.0, 4.0))
#assert.eq(map-axis(trained, -float.inf, (10.0, 50.0)), 10.0)
#assert.eq(map-axis(trained, float.inf, (10.0, 50.0)), 50.0)
#let rev = (type: "continuous", domain: (0.0, 4.0), transform: "reverse")
#assert.eq(map-axis(rev, -float.inf, (10.0, 50.0)), 50.0)
#let flipped = (type: "continuous", domain: (4.0, 0.0))
#assert.eq(map-axis(flipped, float.inf, (10.0, 50.0)), 10.0)
#let logged = (type: "continuous", domain: (1.0, 100.0), transform: "log10")
#assert.eq(map-axis(logged, -float.inf, (10.0, 50.0)), 10.0)


#import "/src/scale/train.typ": map-discrete, train
#import "/src/render/layer-prep.typ": prepare-layers
#import "/src/scale/oob.typ": filter-oob, oob-plans

#assert.eq(map-discrete(-float.inf, ("a", "b"), (10.0, 50.0)), 10.0)
#assert.eq(map-discrete(float.inf, ("a", "b"), (10.0, 50.0)), 50.0)
#assert.eq(
  map-discrete(float.inf, ("a", "b"), (10.0, 50.0), reverse: true),
  10.0,
)

#let limited = (
  x: (
    type: "continuous",
    domain: (2, 5),
    transform: "identity",
    spec: (aesthetic: "x", type: "continuous", limits: (2, 5), oob: "drop"),
  ),
)
#let kept = filter-oob(
  (
    (
      kind: "layer",
      data: ((v: -float.inf), (v: 3), (v: 8)),
      mapping: (
        x: "v",
      ),
    ),
  ),
  oob-plans(limited),
)
#assert.eq(kept.layers.at(0).data, ((v: -float.inf), (v: 3)))

#let ribbon = plot(
  data: ((x: 1, y: 1), (x: 2, y: 3), (x: 3, y: 2)).map(r => (
    ..r,
    top: float.inf,
  )),
  mapping: aes(x: "x", y: "y"),
  layers: (geom-ribbon(mapping: aes(ymin: "y", ymax: "top")),),
  as-spec: true,
)
#let trained = train(
  scales: ribbon.scales,
  layers: ribbon.layers,
  mapping: ribbon.mapping,
  data: ribbon.data,
)
#assert.eq(trained.y.domain, (1.0, 3.0))

#let step = plot(
  data: d,
  mapping: aes(x: "x", weight: "w"),
  layers: (geom-step(stat: stat-ecdf()),),
  as-spec: true,
)
#let stepped = train(
  layers: prepare-layers(step.layers, step.mapping, step.data),
  mapping: step.mapping,
  data: step.data,
)
#assert.eq(stepped.x.domain, (1.0, 3.0))
#assert.eq(stepped.y.domain, (0.0, 1.0))

#import "/src/scale/train.typ": map-axis-data
#let pre = (
  type: "continuous",
  domain: (0.0, 2.0),
  transform: "log10",
  pre-transformed: true,
)
#assert.eq(map-axis-data(pre, float.inf, (10.0, 50.0)), 50.0)

#import "/src/render/domain.typ": _extend-domain
#let axis(domain) = (x: (type: "continuous", domain: domain))
#assert.eq(
  _extend-domain(axis((1.0, 3.0)), "x", -float.inf, float.inf).x.domain,
  (1.0, 3.0),
)
#assert.eq(
  _extend-domain(axis((3.0, 1.0)), "x", 0.5, float.inf).x.domain,
  (3.0, 0.5),
)
#assert.eq(
  _extend-domain(axis((1.0, 3.0)), "x", float.nan, 4.0).x.domain,
  (1.0, 4.0),
)
#assert.eq(_extend-domain((:), "x", 0.0, float.inf), (:))

ECDF pad and infinite position tests passed.
