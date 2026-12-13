// `with-shadow` and `with-halo` tag a layer record; `shadow-layer` builds the
// offset copy that the panel draws under the layer, and `layer-halo` resolves
// the casing paint against the theme.

#import "../../src/effects.typ": (
  layer-halo, shadow-layer, shadow-pass, with-halo, with-shadow,
)
#import "../../src/geom/col.typ": geom-col
#import "../../src/geom/line.typ": geom-line
#import "../../src/geom/text.typ": geom-text
#import "../../src/geom/boxplot.typ": geom-boxplot
#import "../../src/geom/point.typ": geom-point
#import "../../src/utils/late-binding.typ": after-scale

// The defaults: a soft dark shadow down and to the right.
#let s = with-shadow(geom-col())
#assert.eq(s.shadow, (dx: 0.6pt, dy: 0.6pt, colour: auto, alpha: 0.35))

// An array of layers is tagged layer by layer.
#let pair = with-shadow((geom-col(), geom-line()), dx: 1pt, dy: -1pt)
#assert.eq(pair.len(), 2)
#assert(pair.all(l => l.shadow.dx == 1pt and l.shadow.dy == -1pt))

// The shadow copy pins colour, fill and alpha, so mapped paint gives way.
#let theme = (ink: black, paper: white)
#let copy = shadow-layer(with-shadow(geom-col(), colour: red), theme)
#assert.eq(copy.params.colour, red)
#assert.eq(copy.params.fill, red)
#assert.eq(copy.params.alpha, 0.35)
#assert.eq(copy.at("shadow", default: none), none)

// `auto` takes the theme ink.
#let inked = shadow-layer(with-shadow(geom-col()), theme)
#assert.eq(inked.params.fill, black)

// A paint the layer turns off stays off, so a hollow mark stays hollow.
#let hollow = shadow-layer(with-shadow(geom-col(fill: none)), theme)
#assert.eq(hollow.params.fill, none)
#assert.eq(hollow.params.colour, black)

// Secondary paints follow the shadow too.
#let box = shadow-layer(with-shadow(geom-boxplot(), colour: blue), theme)
#assert.eq(box.params.outlier-colour, blue)
#let txt = shadow-layer(with-shadow(geom-text(segment: true)), theme)
#assert.eq(txt.params.segment-colour, black)

// The shadow of a haloed layer has no casing of its own.
#let both = shadow-layer(with-shadow(with-halo(geom-line())), theme)
#assert.eq(both.at("halo", default: none), none)

// Halo defaults, and the paint against the theme.
#let h = with-halo(geom-text())
#assert.eq(h.halo, (colour: auto, width: 1pt))
#assert.eq(layer-halo(h, theme), (paint: white, width: 1pt))
#assert.eq(layer-halo(with-halo(geom-text(), colour: navy), theme).paint, navy)
#assert.eq(layer-halo(geom-text(), theme), none)

// Only one of colour and fill set: the copy paints only that one, so a point
// with a mapped colour casts a hollow shadow, like the point itself.
#let ring = shadow-layer(
  with-shadow(geom-point()),
  theme,
  mapping: (x: "x", y: "y", colour: "g"),
)
#assert.eq(ring.params.colour, black)
#assert.eq(ring.params.fill, none)
#let disc = shadow-layer(with-shadow(geom-point(fill: red)), theme)
#assert.eq(disc.params.colour, none)
#assert.eq(disc.params.fill, black)

// The shadow pass drops an `after-scale` paint, which would recolour the
// pinned shadow paint, and keeps the rest of the mapping.
#let tinted = (x: "x", y: "y", colour: "g", fill: after-scale(c => c))
#let pass = shadow-pass(
  with-shadow(geom-point()),
  (theme: theme, resolve-mapping: _ => tinted),
)
#assert.eq((pass.ctx.resolve-mapping)(pass.layer), (x: "x", y: "y", colour: "g"))
#assert.eq(pass.layer.params.fill, black)

// A staged `after-scale` paint keeps its source column in the shadow pass, so
// the shadow groups its rows the way the layer does.
#let staged = (
  x: "x",
  y: "y",
  colour: (kind: "after-scale", expr: (c, _) => c, source: "g"),
)
#let grouped = shadow-pass(
  with-shadow(geom-line()),
  (theme: theme, resolve-mapping: _ => staged),
)
#assert.eq((grouped.ctx.resolve-mapping)(grouped.layer).colour, "g")
