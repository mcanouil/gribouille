///! Coordinate-level transformation via `coord_transform()`.

#import "../scale/transform.typ": (
  check-increasing, check-transform, check-transform-domain, is-custom,
  resolve-transform,
)
#import "contract.typ": coord-base
#import "expand.typ": apply-expand

// coord-transform warps the view at mapping time. Skips axes whose scale
// already pre-transformed the data: pre- and post-stat warps don't compose.
#let _apply-coord-transform(trained, transforms) = {
  for axis in ("x", "y") {
    let t = transforms.at(axis)
    if t == "identity" { continue }
    let entry = trained.at(axis, default: none)
    if entry == none or entry.type != "continuous" { continue }
    if entry.at("pre-transformed", default: false) { continue }
    if is-custom(t) {
      for bound in entry.domain {
        check-transform-domain("coord-transform", axis, bound, bound, t)
      }
      check-increasing("coord-transform", axis, entry.domain, t)
    }
    let new-entry = entry
    new-entry.insert("transform", t)
    trained.insert(axis, new-entry)
  }
  trained
}

/// Transform the displayed coordinates after statistics have run.
///
/// Sets the per-axis `transform` so the trained scale's view is warped at
/// mapping time. Accepts the same values as `transform:` on
/// a \@scale-continuous scale.
///
/// When a positional scale already sets `transform:`, `coord-transform`
/// overrides it for that axis.
///
/// \@category Coord
/// \@stability stable
///
/// \@param x Transform for the x axis: `"identity"`, `"log10"`, `"sqrt"`,
///   `"asinh"`, `"pseudo-log"`, `"reverse"`, or the result
///   of \@transform-pseudo-log or \@transform-custom.
///
/// \@param y Transform for the y axis, with the same values as `x`.
///
/// \@returns Coordinate dictionary consumed by \@plot.
///
/// \@examples Log10 the x and y axes without setting `transform:` on each scale.
/// ```
/// //| alt: "Scatter chart with both axes log10-transformed at the coordinate level; three points (1, 1), (10, 100), (100, 10000) fall on a straight line in log space."
/// #let d = (
///   (x: 1, y: 1),
///   (x: 10, y: 100),
///   (x: 100, y: 10000),
/// )
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y"),
///   layers: (geom-point(size: 3pt),),
///   coord: coord-transform(x: "log10", y: "log10"),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@see \@plot, \@scale-continuous, \@transform-pseudo-log, \@transform-custom
#let coord-transform(x: "identity", y: "identity") = {
  check-transform("coord-transform", "x", x)
  check-transform("coord-transform", "y", y)
  let x = resolve-transform(x)
  let y = resolve-transform(y)
  (
    coord-base("transform")
      + (
        x: x,
        y: y,
        train: trained => apply-expand(
          _apply-coord-transform(trained, (x: x, y: y)),
        ),
      )
  )
}
