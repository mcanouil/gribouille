// Dodged columns with mixed per-row widths pack each category by their own
// widths, whatever the dodge `width`.
//
// A column draws its centre at `c + offset * span`, where the span is the
// category width times the dodge width, and its half-width from
// `dodge-bar-half`. The asserts read both on a category width of 1, so they are
// fractions of the category.

#import "../../src/position/dodge.typ": apply, dodge-bar-half, dodge-half
#import "../../src/position/jitterdodge.typ"

#let assert-close(a, b, tol: 1e-9) = {
  assert(
    calc.abs(a - b) < tol,
    message: "expected " + repr(a) + " ~= " + repr(b),
  )
}

#let rows = (
  (x: 1, g: "a", width: 0.3),
  (x: 1, g: "b", width: 0.7),
)
#let mapping = (x: "x", fill: "g")

// Widths 0.3 and 0.7 plus one 0.1 gap need 1.1 of the category, so the pack
// shrinks by 1 / 1.1: slots 0.3 / 1.1 and 0.7 / 1.1, centred from the left
// edge of the category.
#let scale = 1 / 1.1
#let slots = (0.3 * scale, 0.7 * scale)
#let centres = (
  -0.5 + slots.at(0) / 2,
  -0.5 + slots.at(0) + 0.1 * scale + slots.at(1) / 2,
)

#for dodge-width in (0.5, 0.9, 1.5) {
  let out = apply(rows, mapping, params: (width: dodge-width)).data
  for (i, row) in out.enumerate() {
    assert-close(row._dodge-offset * dodge-width, centres.at(i))
    assert-close(dodge-bar-half(row, 0.45, 1), slots.at(i) / 2)
  }
}

// A row with no `width` takes the dodge width, the same for every layer of the
// group: 0.3 and 0.9 with one 0.1 gap need 1.3, so the pack shrinks by 1 / 1.3.
#let partial = (rows.at(0), (x: 1, g: "b"))
#let fallback = apply(partial, mapping, params: (width: 0.9)).data
#assert-close(dodge-bar-half(fallback.at(1), 0.45, 1), 0.9 / 1.3 / 2)

// Other dodged marks take their own width as a fraction of the slot, so an
// error bar 0.4 wide sits inside its column whatever the dodge width.
#for dodge-width in (0.3, 0.9) {
  let row = apply(rows, mapping, params: (width: dodge-width)).data.at(0)
  assert-close(dodge-half(row, 0.4 / 2), 0.4 * slots.at(0) / 2)
}

// Jitter-dodge keeps each point inside its packed slot, whatever its dodge
// width: a jitter far wider than the slot is capped at the slot edge. It packs
// with no padding, so the slots are 0.3 and 0.7, centred at -0.35 and 0.15.
#let spread = (
  range(1, 11).map(x => rows.map(r => r + (x: x, y: 1))).join()
)
#let jittered = jitterdodge.apply(
  spread,
  mapping + (y: "y"),
  params: (dodge-width: 1.5, width: 10),
).data
#for (i, row) in jittered.enumerate() {
  let k = calc.rem(i, 2)
  let reach = calc.abs(row.x - (spread.at(i).x + (-0.35, 0.15).at(k)))
  assert(reach <= (0.3, 0.7).at(k) / 2 + 1e-9, message: repr((i, reach)))
}

// A pack narrower than the category sits centred on its x: widths 0.2 and 0.3
// with one 0.1 gap span 0.6, from -0.3 to 0.3.
#let narrow = (
  (x: 1, g: "a", width: 0.2),
  (x: 1, g: "b", width: 0.3),
)
#for dodge-width in (0.5, 0.9) {
  let out = apply(narrow, mapping, params: (width: dodge-width)).data
  for (row, centre) in out.zip((-0.2, 0.15)) {
    assert-close(row._dodge-offset * dodge-width, centre)
  }
}

// Uniform widths keep their path: a column takes its own width over the
// padded share of the category, and the dodge width only spreads the centres.
#let uniform = rows.map(r => r + (width: 0.5))
#let even = apply(uniform, mapping, params: (width: 0.5, padding: 0.1)).data
#assert-close(even.at(0)._dodge-offset, -0.25)
#assert-close(dodge-bar-half(even.at(0), 0.45, 1), 0.45 * 0.9 / 2)
#assert.eq(even.at(0).at("_dodge-slot", default: none), none)

mixed dodge widths passed.
