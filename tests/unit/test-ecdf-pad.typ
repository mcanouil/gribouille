// `stat-ecdf()` pads each group with `(-inf, 0)` and `(inf, 1)` by default,
// so the curve starts on the baseline and ends at one; `pad: false` drops the
// two rows. Infinite positions do not train a scale and map to the panel edges.

#import "/lib.typ": *
#import "/src/stat/ecdf.typ" as ecdf
#import "/src/scale/train.typ": map-axis

#let d = ((x: 1, w: 2), (x: 2, w: 1), (x: 3, w: 1))
#let m = (x: "x", weight: "w")

#let padded = ecdf.apply(d, m, params: stat-ecdf().params).data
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
      params: stat-ecdf().params,
    )
    .data
)
#assert.eq(zero.slice(0, 2), ((x: -float.inf, y: 0.0), (x: 0.0, y: 0.0)))

#assert.eq(ecdf.apply((), m, params: stat-ecdf().params).data, ())

#let trained = (type: "continuous", domain: (0.0, 4.0))
#assert.eq(map-axis(trained, -float.inf, (10.0, 50.0)), 10.0)
#assert.eq(map-axis(trained, float.inf, (10.0, 50.0)), 50.0)
#let rev = (type: "continuous", domain: (0.0, 4.0), transform: "reverse")
#assert.eq(map-axis(rev, -float.inf, (10.0, 50.0)), 50.0)
#let flipped = (type: "continuous", domain: (4.0, 0.0))
#assert.eq(map-axis(flipped, float.inf, (10.0, 50.0)), 10.0)
#let logged = (type: "continuous", domain: (1.0, 100.0), transform: "log10")
#assert.eq(map-axis(logged, -float.inf, (10.0, 50.0)), 10.0)

ECDF pad tests passed.
