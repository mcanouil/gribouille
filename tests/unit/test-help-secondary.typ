// Unit tests for help-secondary.

#import "../../src/scale/secondary.typ": help-secondary

#let f = help-secondary((0, 50), (0, 100))
#assert.eq(f(0), 0)
#assert.eq(f(50), 100)
#assert.eq(f(25), 50)

// A shifted and reversed mapping.
#let g = help-secondary((0, 100), (32, 212))
#assert.eq(g(0), 32)
#assert.eq(g(100), 212)
#assert.eq(g(50), 122)
#let r = help-secondary((0, 10), (10, 0))
#assert.eq(r(2), 8)

help-secondary tests passed.
