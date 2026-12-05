// Dodged columns with mixed per-row widths pack each category by their own
// widths, whatever the dodge `width`.
//
// A column draws its centre at `c + offset * span`, where the span is the
// category width times the dodge width, and its half-width from
// `dodge-bar-half`. The asserts read both on a category width of 1, so they are
// fractions of the category.

#import "../../src/position/dodge.typ": apply, dodge-bar-half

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

// Uniform widths keep their path: a column takes its own width over the
// padded share of the category, and the dodge width only spreads the centres.
#let uniform = rows.map(r => r + (width: 0.5))
#let even = apply(uniform, mapping, params: (width: 0.5, padding: 0.1)).data
#assert-close(even.at(0)._dodge-offset, -0.25)
#assert-close(dodge-bar-half(even.at(0), 0.45, 1), 0.45 * 0.9 / 2)
#assert.eq(even.at(0).at("_dodge-slot", default: none), none)

mixed dodge widths passed.
