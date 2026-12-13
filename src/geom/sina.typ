#import "../position/apply.typ": assert-position
#import "../position/beeswarm.typ": position-beeswarm
#import "../utils/errors.typ": assert-alpha
#import "../layer.typ": split-aes-params
#import "point.typ": geom-point, spec as point-spec

///! Point wrapper that fills the silhouette of a violin.
///!
///! Sugar for a scatter of per-group observations spread sideways inside the
///! envelope of \@geom-violin; equivalent to
///! `geom-point(position: position-beeswarm(scale: "area", width: 0.45))`.

/// Sina layer: points spread sideways inside the violin envelope.
///
/// Mapping must provide `x` and `y`.
/// Each group of points shares a column whose width follows the density of its values.
/// The scale is the one of \@geom-violin, so the two geoms overlay without further settings when no `colour`, `fill` or `weight` aesthetic splits or weights the groups.
/// The position buckets rows by x only, so with such an aesthetic the points can leave the outline of their violin.
/// A discrete (categorical) x is spread directly.
/// The spread is deterministic: there is no seed.
/// Customise the spread by passing `position: position-beeswarm(...)`.
///
/// \@category Geoms
/// \@subcategory Points
/// \@stability experimental
///
/// \@param mapping Layer-specific aesthetic mapping built with \@aes. Must map `x` and `y`.
///
/// \@param data Layer-specific dataset, or a function applied to the plot data returning the layer frame. Falls back to the plot data when `none`.
///
/// \@param size Marker size (a Typst length). `auto` resolves via the size scale.
///
/// \@param colour Fixed marker colour. `auto` resolves via the colour scale.
///
/// \@param fill Fixed marker fill for fillable shapes. `auto` resolves via the fill scale.
///
/// \@param stroke Marker outline thickness. `auto` honours the stroke aesthetic.
///
/// \@param alpha Marker opacity in `[0, 1]`.
///
/// \@param shape Marker shape keyword or literal glyph. `auto` honours the shape scale.
///
/// \@param stat Statistical transform name. Usually `"identity"`.
///
/// \@param position Position adjustment. Defaults to `position-beeswarm(scale: "area", width: 0.45)`.
///
/// \@param key Legend glyph override built with a `draw-key-*` helper. `auto` picks the default for the geom.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer's mapping.
///
/// \@returns Layer dictionary consumed by \@plot.
///
/// \@examples Points inside the violin of the same data.
/// ```
/// //| alt: "Violins for groups a and b on the x-axis over values on the y-axis, each with points spread inside its silhouette; group b sits higher and its points fill a wider shape."
/// #let d = ()
/// #for grp in ("a", "b") {
///   for i in range(0, 60) {
///     d.push((grp: grp, y: calc.sin(i * 0.7) + calc.sin(i * 1.9) + (if grp == "b" { 3 } else { 0 })))
///   }
/// }
/// #plot(
///   data: d,
///   mapping: aes(x: "grp", y: "y"),
///   layers: (geom-violin(alpha: 0.3), geom-sina(size: 2pt)),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@see \@geom-beeswarm, \@position-beeswarm, \@geom-violin
#let geom-sina(
  mapping: none,
  data: none,
  size: auto,
  colour: auto,
  fill: auto,
  stroke: auto,
  alpha: auto,
  shape: auto,
  stat: "identity",
  position: auto,
  key: auto,
  inherit-aes: true,
  ..args,
) = {
  let scope = args.named().at("_scope", default: "geom-sina")
  let position = if position == auto {
    position-beeswarm(scale: "area", width: 0.45)
  } else {
    position
  }
  assert-position(scope, position)
  assert-alpha(scope, alpha)
  geom-point(
    mapping: mapping,
    data: data,
    size: size,
    stroke: stroke,
    fill: fill,
    colour: colour,
    alpha: alpha,
    shape: shape,
    stat: stat,
    position: position,
    key: key,
    inherit-aes: inherit-aes,
    ..split-aes-params(scope, args, point-spec.reads),
    _scope: scope,
  )
}
