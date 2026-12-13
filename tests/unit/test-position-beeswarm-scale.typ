// position-beeswarm(scale:): offsets follow the envelope of a violin.

#import "../../src/position/apply.typ": apply-position
#import "../../src/position/beeswarm.typ": position-beeswarm
#import "../../src/utils/kde.typ": bw-nrd0, kde-1d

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

// `scale: "area"`: the grid peak is never below the peak at the points, so no
// offset grows. The stretched bucket has half the peak, so it is half as wide
// as the first, row for row.
#let by-area = run(scale: "area")
#let w = offsets(by-width)
#let a = offsets(by-area)
#for i in range(8) {
  assert(calc.abs(a.at(i)) <= calc.abs(w.at(i)) + 1e-12)
  assert(close(a.at(i + 8), a.at(i) / 2))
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

// Under `"area"` the peak is the one `stat-ydensity` uses: the maximum of its
// density grid, which sits above the density at any observation when the
// observations are far apart.
// Offsets are `width × (2·v − 1) × density / grid peak`, with `v` the van der
// Corput value of the rank in y order: 0.5, 0.25, 0.75, 0.125 for the rows at
// y = 0, 0.1, 2, 2.1.
#let sparse = ((0.0, 0.5), (2.0, 0.75), (0.1, 0.25), (2.1, 0.125))
#let sparse-ys = sparse.map(p => p.first())
#let sparse-bw = bw-nrd0(sparse-ys)
#let norm = 1 / (sparse-bw * calc.sqrt(2 * calc.pi))
#let density-at(y) = (
  sparse-ys.map(v => calc.exp(-0.5 * calc.pow((y - v) / sparse-bw, 2))).sum()
    * norm
    / sparse-ys.len()
)
#let grid-peak = calc.max(
  ..kde-1d(
    sparse-ys.map(y => (x: y, w: 1)),
    trim: true,
  )
    .rows
    .map(r => r.density),
)
#assert(grid-peak > calc.max(..sparse-ys.map(density-at)))
#let sparse-rows = apply-position(
  "beeswarm",
  sparse-ys.map(y => (x: 1, y: y)),
  (x: "x", y: "y"),
  params: position-beeswarm(scale: "area", width: 1).params,
).data
#for (i, (y, v)) in sparse.enumerate() {
  assert(close(
    sparse-rows.at(i).x - 1,
    (2 * v - 1) * density-at(y) / grid-peak,
  ))
}
