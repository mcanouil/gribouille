// position-stack(vjust:) moves the y of a row inside its segment and leaves
// ymin and ymax alone.

#import "../../src/position/apply.typ": apply-position
#import "../../src/position/stack.typ": position-stack

#let mapping = (x: "x", y: "y")
#let rows = ((x: 1, y: 3), (x: 1, y: 5))
#let run(..args) = {
  apply-position(
    "stack",
    rows,
    mapping,
    params: position-stack(..args).params,
  ).data
}
#let col(d, k) = d.map(r => r.at(k))

#let top = run()
#let mid = run(vjust: 0.5)
#let bot = run(vjust: 0)
#assert.eq(col(top, "y"), col(top, "ymax"))
#assert.eq(col(mid, "y"), (6.5, 2.5))
#assert.eq(col(bot, "y"), col(top, "ymin"))
#assert.eq(col(mid, "ymin"), col(top, "ymin"))
#assert.eq(col(mid, "ymax"), col(top, "ymax"))

// The shifted baseline is added once.
#let sil = run(offset: "silhouette", vjust: 0.5)
#assert.eq(col(sil, "y"), (2.5, -1.5))
