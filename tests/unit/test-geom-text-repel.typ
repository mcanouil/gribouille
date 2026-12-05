// Constructor surface + end-to-end render smoke for `repel: true` on
// text/label/typst geoms. Compile is the assertion: the renderer must
// pre-measure label sizes, run repel before opening cetz canvas, and
// the geom must read the offsets at draw time.

#import "../../src/aes.typ": aes
#import "../../src/coord/cartesian.typ": coord-cartesian
#import "../../src/geom/label-draw.typ": (
  compute-repel-placements, repel-params-of,
)
#import "../../src/geom/text.typ": geom-text
#import "../../src/geom/label.typ": geom-label
#import "../../src/geom/typst.typ": geom-typst
#import "../../src/plot.typ": plot
#import "../../src/utils/arrow.typ": arrow

// Constructor wiring on each of the three geoms.
#let t = geom-text(repel: true)
#assert.eq(t.params.repel, true)
#assert.eq(t.params.point-padding, 0.05)
#assert.eq(t.params.max-iter, 100)
#assert.eq(t.params.force-pull, 0.1)
#assert.eq(t.params.force-push, 0.2)
#assert.eq(t.params.force-segment, 0.3)
#assert.eq(t.params.seed, 0)

#let l = geom-label(repel: true, seed: 42)
#assert.eq(l.params.repel, true)
#assert.eq(l.params.seed, 42)

#let g = geom-typst(repel: true, max-iter: 50)
#assert.eq(g.params.repel, true)
#assert.eq(g.params.max-iter, 50)

// End-to-end render with clustered points so repel actually moves labels.
#let d = (
  (x: 1.0, y: 1.0, lab: "a"),
  (x: 1.05, y: 1.05, lab: "b"),
  (x: 1.1, y: 1.0, lab: "c"),
  (x: 1.0, y: 1.1, lab: "d"),
)

#plot(
  data: d,
  mapping: aes(x: "x", y: "y", label: "lab"),
  layers: (geom-text(repel: true, segment: true),),
  width: 10cm,
  height: 6cm,
)

#plot(
  data: d,
  mapping: aes(x: "x", y: "y", label: "lab"),
  layers: (geom-label(repel: true, segment: true, arrow: arrow()),),
  width: 10cm,
  height: 6cm,
)

// The nudge sets the repel start: a lone label clear of its anchor stays at
// the nudged centre, and the placement keeps the data anchor for the
// connector. A `length` nudge is in canvas units, so no scale maths applies.
#let ctx = (
  trained: (
    x: (type: "continuous", domain: (0, 10)),
    y: (type: "continuous", domain: (0, 10)),
  ),
  px-range: (0.0, 10.0),
  py-range: (0.0, 10.0),
  coord: coord-cartesian(),
)
#let nudged = geom-text(repel: true, nudge-x: -3cm, nudge-y: 2cm)
#let placements = compute-repel-placements(
  ctx,
  nudged,
  (x: "x", y: "y"),
  ((x: 5, y: 5),),
  ((w: 1.0, h: 0.4),),
  repel-params-of(nudged.params),
  none,
)
#let (ax, ay) = placements.first().anchor
#let (lx, ly) = placements.first().centre
#assert(calc.abs(ax - 5) < 1e-6 and calc.abs(ay - 5) < 1e-6)
#assert(calc.abs(lx - 2) < 0.05 and calc.abs(ly - 7) < 0.05)

// The panel rectangle on the draw context bounds the repel: the same nudge
// toward the left edge stops where the padded box meets the edge: half the
// label width plus the layer's `box-padding`.
#let bounded-ctx = ctx + (panel-aabb: (x-lo: 0, y-lo: 0, x-hi: 10, y-hi: 10))
#let to-edge = geom-text(repel: true, nudge-x: -6cm)
#let edge-placement(draw-ctx, layer) = {
  compute-repel-placements(
    draw-ctx,
    layer,
    (x: "x", y: "y"),
    ((x: 5, y: 5),),
    ((w: 1.0, h: 0.4),),
    repel-params-of(layer.params),
    none,
  )
    .first()
    .centre
}
#assert(
  calc.abs(
    edge-placement(bounded-ctx, to-edge).at(0)
      - (0.5 + to-edge.params.box-padding),
  )
    < 1e-6,
)

// A panel that does not clip leaves the label at its start, past the edge.
#let unclipped-ctx = bounded-ctx + (coord: coord-cartesian(clip: false))
#assert(edge-placement(unclipped-ctx, to-edge).at(0) < 0)

// A layer that opts out of the clip also keeps its label past the edge.
#assert(edge-placement(bounded-ctx, to-edge + (clip: false)).at(0) < 0)

geom-text/label/typst repel smoke test passed.
