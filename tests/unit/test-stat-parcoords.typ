// stat-parcoords: wide rows become one path per row over the variables.

#import "../../src/stat/apply.typ": apply-stat, setup-stat, stat-default-params
#import "../../src/stat/parcoords.typ": stat-parcoords

#let d = (
  (a: 0, b: 10, c: 5),
  (a: 5, b: 20, c: 5),
  (a: 10, b: 30, c: 5),
)
#let params(..over) = (
  stat-default-params("parcoords") + (vars: ("a", "b", "c")) + over.named()
)
#let run(p) = apply-stat("parcoords", d, (:), setup-stat("parcoords", d, (:), p))

// --- uniminmax: each variable spans [0, 1]; a constant sits at 0.5 -----------
#let r = run(params())
#assert.eq(r.data.len(), 9)
#assert.eq(r.data.slice(0, 3).map(p => p.x), ("a", "b", "c"))
#assert.eq(r.data.slice(0, 3).map(p => p.y), (0.0, 0.0, 0.5))
#assert.eq(r.data.slice(3, 6).map(p => p.y), (0.5, 0.5, 0.5))
#assert.eq(r.data.slice(6, 9).map(p => p.y), (1.0, 1.0, 0.5))
#assert.eq(r.data.map(p => p.group), ("0",) * 3 + ("1",) * 3 + ("2",) * 3)
#assert.eq(r.mapping.x, "x")
#assert.eq(r.mapping.y, "y")
#assert.eq(r.mapping.group, "group")

// --- std: centred, unit sample sd; a constant sits at 0 ----------------------
#let s = run(params(scale: "std"))
#assert.eq(s.data.slice(0, 3).map(p => p.y), (-1.0, -1.0, 0.0))
#assert.eq(s.data.slice(3, 6).map(p => p.y), (0.0, 0.0, 0.0))

// --- none: raw values ---------------------------------------------------------
#let n = run(params(scale: "none"))
#assert.eq(n.data.slice(0, 3).map(p => p.y), (0.0, 10.0, 5.0))

// --- missing cells drop the point, not the row -------------------------------
#let gap = ((a: 0, b: none, c: 1), (a: 4, b: 2, c: 3))
#let g = apply-stat(
  "parcoords",
  gap,
  (:),
  setup-stat("parcoords", gap, (:), params()),
)
#assert.eq(g.data.slice(0, 2).map(p => p.x), ("a", "c"))
#assert.eq(g.data.len(), 5)

// --- other columns travel with every point -----------------------------------
#let tagged = ((a: 0, b: 1, kind: "p"), (a: 1, b: 0, kind: "q"))
#let t = apply-stat(
  "parcoords",
  tagged,
  (:),
  setup-stat("parcoords", tagged, (:), params(vars: ("a", "b"))),
)
#assert.eq(t.data.map(p => p.kind), ("p", "p", "q", "q"))
