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
#let run(rows, p) = apply-stat(
  "parcoords",
  rows,
  (:),
  setup-stat("parcoords", rows, (:), p),
)

// --- uniminmax: each variable spans [0, 1]; a constant sits at 0.5 -----------
#let r = run(d, params())
#assert.eq(r.data.len(), 9)
#assert.eq(r.data.slice(0, 3).map(p => p.x), ("a", "b", "c"))
#assert.eq(r.data.slice(0, 3).map(p => p.y), (0.0, 0.0, 0.5))
#assert.eq(r.data.slice(3, 6).map(p => p.y), (0.5, 0.5, 0.5))
#assert.eq(r.data.slice(6, 9).map(p => p.y), (1.0, 1.0, 0.5))
#assert.eq(
  r.data.map(p => p.group),
  ("_all:0",) * 3 + ("_all:1",) * 3 + ("_all:2",) * 3,
)
#assert.eq(r.mapping.x, "x")
#assert.eq(r.mapping.y, "y")
#assert.eq(r.mapping.group, "group")

// --- std: centred, unit sample sd; a constant sits at 0 ----------------------
#let s = run(d, params(scale: "std"))
#assert.eq(s.data.slice(0, 3).map(p => p.y), (-1.0, -1.0, 0.0))
#assert.eq(s.data.slice(3, 6).map(p => p.y), (0.0, 0.0, 0.0))

// --- none: raw values ---------------------------------------------------------
#let n = run(d, params(scale: "none"))
#assert.eq(n.data.slice(0, 3).map(p => p.y), (0.0, 10.0, 5.0))

// --- missing cells drop the point, not the row -------------------------------
#let gap = ((a: 0, b: none, c: 1), (a: 4, b: 2, c: 3))
#let g = run(gap, params())
#assert.eq(g.data.slice(0, 2).map(p => p.x), ("a", "c"))
#assert.eq(g.data.len(), 5)

// --- other columns travel with every point -----------------------------------
#let tagged = ((a: 0, b: 1, kind: "p"), (a: 1, b: 0, kind: "q"))
#let t = run(tagged, params(vars: ("a", "b")))
#assert.eq(t.data.map(p => p.kind), ("p", "p", "q", "q"))

// --- rescaling is panel-wide, not per partition ------------------------------
// setup sees every row; apply sees one partition, as the layer pass does.
#let panel = setup-stat("parcoords", d, (:), params())
#let part = apply-stat("parcoords", (d.at(1),), (:), panel)
#assert.eq(part.data.map(p => p.y), (0.5, 0.5, 0.5))

// --- group ids stay unique across partitions ---------------------------------
// Each row of `aes(group: "id")` is its own partition, so the id carries the
// partition key.
#let ids = ((a: 0, b: 1, id: "p"), (a: 1, b: 0, id: "q"))
#let id-map = (group: "id")
#let id-params = setup-stat("parcoords", ids, id-map, params(vars: ("a", "b")))
#let gp = apply-stat("parcoords", (ids.at(0),), id-map, id-params)
#let gq = apply-stat("parcoords", (ids.at(1),), id-map, id-params)
#assert.ne(gp.data.first().group, gq.data.first().group)
