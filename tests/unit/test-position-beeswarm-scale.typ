// position-beeswarm(scale:): offsets follow the envelope of a violin.

#import "../../src/position/apply.typ": apply-position
#import "../../src/position/beeswarm.typ": position-beeswarm

#let close(a, b, tol: 1e-9) = calc.abs(a - b) < tol

#let ys = (1.0, 1.1, 1.2, 2.0, 2.05, 2.1, 2.15, 3.0)

// Bucket 1 holds `ys`; bucket 2 holds `ys` stretched by 2, which halves the
// peak density and doubles the bandwidth.
#let d = (
  ys.map(v => (x: 1, y: v)) + ys.map(v => (x: 2, y: 2 * v))
)
#let run(..args) = {
  apply-position(
    "beeswarm",
    d,
    (x: "x", y: "y"),
    params: position-beeswarm(..args).params,
  ).data
}
#let offsets(rows) = (
  rows.enumerate().map(((i, r)) => r.x - (if i < 8 { 1 } else { 2 }))
)

// `scale: "width"` is the default: each bucket peaks on its own.
#let by-width = run()
#assert.eq(by-width, run(scale: "width"))

// `scale: "area"`: the stretched bucket is half as wide, the first is unchanged.
#let by-area = run(scale: "area")
#let w = offsets(by-width)
#let a = offsets(by-area)
#for i in range(8) {
  assert(close(a.at(i), w.at(i)))
  assert(close(a.at(i + 8), w.at(i + 8) / 2))
}

// `scale: "count"` with equal counts matches `"area"`.
#let by-count = offsets(run(scale: "count"))
#for i in range(16) { assert(close(by-count.at(i), a.at(i))) }

// A fixed `bw` replaces the rule of thumb, and `adjust` still multiplies it.
#let fixed = offsets(run(bw: 0.2))
#let adjusted = offsets(run(bw: 0.1, adjust: 2))
#for i in range(16) { assert(close(fixed.at(i), adjusted.at(i))) }
#assert(fixed != w)

// A bucket with one row has no density and stays on its slot.
#let single = apply-position(
  "beeswarm",
  d + ((x: 3, y: 5.0),),
  (x: "x", y: "y"),
  params: position-beeswarm(scale: "area").params,
).data
#assert.eq(single.last().x, 3)
#for i in range(16) { assert(close(single.at(i).x, by-area.at(i).x)) }
