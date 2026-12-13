// A discrete position scale ticks only the levels its `breaks` name, while
// every level in `limits` keeps its slot.

#import "../../src/scale/train.typ": train
#import "../../src/scale/constructors.typ": scale-discrete
#import "../../src/scales.typ": scales
#import "../../src/aes.typ": aes
#import "../../src/render/axis-format.typ": _axis-tick-values

#let data = (
  (x: "a", y: 1),
  (x: "b", y: 2),
  (x: "d", y: 3),
)
#let mapping = aes(x: "x", y: "y")

#let trained-with(scale) = train(
  scales: scales(x: scale),
  layers: ((mapping: mapping, data: data, name: "point"),),
  mapping: mapping,
  data: data,
  aesthetics: ("x", "y"),
).x

#let limits = ("a", "b", "gap", "d")

#let spaced = trained-with(scale-discrete(
  limits: limits,
  breaks: ("a", "b", "d"),
))
#assert.eq(spaced.domain, limits)
#assert.eq(_axis-tick-values(spaced), ("a", "b", "d"))

// The ticks follow the level order, not the order of `breaks`, and a name
// outside the levels ticks nothing.
#let reordered = trained-with(scale-discrete(
  limits: limits,
  breaks: ("d", "zz", "a"),
))
#assert.eq(_axis-tick-values(reordered), ("a", "d"))

#let blank = trained-with(scale-discrete(limits: limits, breaks: none))
#assert.eq(_axis-tick-values(blank), ())

#let all = trained-with(scale-discrete(limits: limits))
#assert.eq(_axis-tick-values(all), limits)
