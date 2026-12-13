// `at-panel` tags a layer with the panels it draws in; `panel-matches` decides
// whether a tagged layer draws in a panel, given that panel's facet values.

#import "../../src/facet/at-panel.typ": at-panel, panel-matches
#import "../../src/geom/point.typ": geom-point
#import "../../src/geom/hline.typ": geom-hline

// An untagged layer draws in every panel.
#let plain = geom-point()
#assert(panel-matches(plain, (g: "a")))
#assert(panel-matches(plain, (:)))

// A dictionary filter matches one value, or any value of an array.
#let one = at-panel(geom-point(), (g: "a"))
#assert.eq(one.at-panel, (g: "a"))
#assert(panel-matches(one, (g: "a")))
#assert(not panel-matches(one, (g: "b")))

#let any = at-panel(geom-point(), (g: ("a", "c")))
#assert(panel-matches(any, (g: "c")))
#assert(not panel-matches(any, (g: "b")))

// Values compare as text, so a numeric filter matches the numeric level.
#let num = at-panel(geom-point(), (g: 2))
#assert(panel-matches(num, (g: "2")))

// Every key of the filter must match.
#let both = at-panel(geom-point(), (r: "x", c: "1"))
#assert(panel-matches(both, (r: "x", c: "1")))
#assert(not panel-matches(both, (r: "x", c: "2")))

// `none` selects the panel of missing values.
#let missing = at-panel(geom-point(), (g: none))
#assert(panel-matches(missing, (g: none)))
#assert(not panel-matches(missing, (g: "a")))

// A function predicate receives the facet values of the panel.
#let fn = at-panel(geom-point(), p => p.g != "a")
#assert(not panel-matches(fn, (g: "a")))
#assert(panel-matches(fn, (g: "b")))

// An array of layers is tagged layer by layer.
#let pair = at-panel((geom-point(), geom-hline(yintercept: 1)), (g: "a"))
#assert.eq(pair.len(), 2)
#assert(pair.all(l => l.at-panel == (g: "a")))
