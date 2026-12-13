// stat-rle: runs of equal values become rect rows.

#import "../../src/stat/apply.typ": apply-stat, stat-default-params
#import "../../src/stat/rle.typ": stat-rle

#let params(..over) = stat-default-params("rle") + over.named()
#let mapping = (x: "x", label: "v")

#let d = (
  (x: 1, v: "a"),
  (x: 2, v: "a"),
  (x: 3, v: "b"),
  (x: 5, v: "a"),
)

// --- centre alignment --------------------------------------------------------
// Boundaries sit half way between runs: 2.5 and 4. The outer edges extend by
// half the nearest gap: 1 - 0.5 and 5 + 1.
#let r = apply-stat("rle", d, mapping, params())
#assert.eq(r.data.map(p => p._value), ("a", "b", "a"))
#assert.eq(r.data.map(p => p._length), (2, 1, 1))
#assert.eq(r.data.map(p => p.xmin), (0.5, 2.5, 4))
#assert.eq(r.data.map(p => p.xmax), (2.5, 4, 6))
#assert.eq(r.data.map(p => p.group), ("0", "1", "2"))
#assert.eq(r.mapping.xmin, "xmin")
#assert.eq(r.mapping.ymax, "ymax")
#assert(r.data.all(p => p.ymin == -float.inf and p.ymax == float.inf))

// --- start alignment ---------------------------------------------------------
// A run starts at its first x and ends at the next run's first x; the last run
// ends one gap after its last x.
#let s = apply-stat("rle", d, mapping, params(align: "start"))
#assert.eq(s.data.map(p => p.xmin), (1, 3, 5))
#assert.eq(s.data.map(p => p.xmax), (3, 5, 7))

// --- keep --------------------------------------------------------------------
#let k = apply-stat("rle", d, mapping, params(keep: "a"))
#assert.eq(k.data.map(p => p.group), ("0", "2"))
#let ks = apply-stat("rle", d, mapping, params(keep: ("b",)))
#assert.eq(ks.data.len(), 1)

// --- order, gaps and degenerate input ----------------------------------------
// Rows are sorted by x, and a missing value splits the runs around it.
#let u = (
  (x: 3, v: true),
  (x: 1, v: true),
  (x: 2, v: none),
  (x: 4, v: true),
)
#let ru = apply-stat("rle", u, mapping, params())
#assert.eq(ru.data.map(p => p._length), (1, 2))
#assert.eq(ru.data.map(p => p.xmin), (0.5, 2.5))

#let one = apply-stat("rle", ((x: 4, v: 1),), mapping, params())
#assert.eq((one.data.at(0).xmin, one.data.at(0).xmax), (3.5, 4.5))

#assert.eq(apply-stat("rle", (), mapping, params()).data, ())
#assert.eq(apply-stat("rle", d, (x: "x"), params()).data, ())

#assert.eq(stat-rle().params, (align: "center", keep: auto))

// --- contract ----------------------------------------------------------------
#import "../../src/stat/info.typ": stat-info, stat-names
#assert.eq(
  stat-info("rle").outputs,
  ("x", "xmin", "xmax", "ymin", "ymax", "group", "_value", "_length"),
)
#assert("rle" in stat-names())
// The output mapping names the `x` column the rows carry, whatever the input
// column was called.
#let renamed = apply-stat(
  "rle",
  ((t: 1, v: 1), (t: 2, v: 2)),
  (x: "t", label: "v"),
  params(),
)
#assert.eq(renamed.mapping.x, "x")

// An empty string is a missing cell too, as in the other stats.
#let em = apply-stat(
  "rle",
  ((x: 1, v: "a"), (x: 2, v: ""), (x: 3, v: ""), (x: 4, v: "a")),
  mapping,
  params(),
)
#assert.eq(em.data.map(p => p._length), (1, 1))
