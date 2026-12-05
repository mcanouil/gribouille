#import "../position/apply.typ": assert-position
#import "../utils/errors.typ": assert-alpha, assert-linetype
#import "../layer.typ": make-layer, split-aes-params
#import "../utils/bin.typ": check-bin-params
#import "line.typ": spec as line-spec
#import "../stat/bin.typ": stat-bin

///! Line connecting binned counts along x.
///!
///! Equivalent to \@geom-histogram but draws a polyline through bin
///! midpoints rather than bars. Uses \@stat-bin under the hood; choose
///! either `bins` or `binwidth`.

/// Frequency polygon: a line through per-bin counts of the x aesthetic.
///
/// \@category Geoms
/// \@subcategory Bars and histograms
/// \@stability stable
///
/// \@param mapping Layer-specific aesthetic mapping built with \@aes. Must map `x`.
///
/// \@param data Layer-specific dataset, or a function applied to the plot data returning the layer frame. Falls back to the plot data when `none`.
///
/// \@param bins Target number of bins when `binwidth` is `none`.
///
/// \@param binwidth Fixed bin width. Overrides `bins` when set.
///
/// \@param stroke Line thickness (a Typst length).
///
/// \@param colour Fixed line colour. `auto` resolves via the colour scale.
///
/// \@param alpha Line opacity in `[0, 1]`.
///
/// \@param linetype Dash keyword. `auto` honours the linetype scale.
///
/// \@param position Position adjustment name. Usually `"identity"`.
///
/// \@param stat Statistical transform. `auto` builds the geom's default stat from the parameters above; pass a stat name or stat object to override.
///
/// \@param key Legend glyph override built with a `draw-key-*` helper. `auto` picks the default for the geom.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer's mapping.
///
/// \@returns Layer dictionary consumed by \@plot.
///
/// \@examples Twelve-bin frequency polygon over a noisy series.
/// ```
/// //| alt: "Frequency polygon with 12 bins along x connecting bin counts of 40 noisy observations as a polyline."
/// #let d = range(0, 40).map(i => (
///   x: calc.sin(i * 0.3) * 5 + i * 0.2,
/// ))
/// #plot(
///   data: d,
///   mapping: aes(x: "x"),
///   layers: (geom-freqpoly(bins: 12, stroke: 1pt),),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@examples Map `colour` to overlay frequency polygons per group on the
/// same axes.
/// ```
/// //| alt: "Two overlaid frequency polygons of x with 12 bins coloured by group (a, b) via the colour aesthetic."
/// #let d = ()
/// #for grp in ("a", "b") {
///   for i in range(0, 40) {
///     d.push((x: calc.sin(i * 0.3) * 5 + i * 0.2 + (if grp == "b" { 2 } else { 0 }), grp: grp))
///   }
/// }
/// #plot(
///   data: d,
///   mapping: aes(x: "x", colour: "grp"),
///   layers: (geom-freqpoly(bins: 12, stroke: 1pt),),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@see \@geom-histogram, \@stat-bin, \@geom-line
#let geom-freqpoly(
  mapping: none,
  data: none,
  bins: 30,
  binwidth: none,
  stroke: auto,
  colour: auto,
  alpha: auto,
  linetype: auto,
  stat: auto,
  position: "identity",
  key: auto,
  inherit-aes: true,
  ..args,
) = {
  let scope = args.named().at("_scope", default: "geom-freqpoly")
  assert-position(scope, position)
  assert-alpha(scope, alpha)
  assert-linetype(scope, linetype)
  make-layer(
    "line",
    scope: scope,
    mapping: mapping,
    data: data,
    params: (
      stroke: stroke,
      colour: colour,
      alpha: alpha,
      linetype: linetype,
    )
      + split-aes-params(scope, args, line-spec.reads),
    stat: if stat == auto {
      check-bin-params(scope, bins, binwidth)
      stat-bin(bins: bins, binwidth: binwidth)
    } else { stat },
    position: position,
    key: key,
    inherit-aes: inherit-aes,
  )
}
