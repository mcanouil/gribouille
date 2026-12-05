///! Contour-line geom. Wraps \@stat-contour over the grouped-path renderer.

#import "../position/apply.typ": assert-position
#import "../utils/errors.typ": assert-alpha, assert-linetype
#import "../layer.typ": make-layer, split-aes-params
#import "../utils/contour-grid.typ": check-level-params
#import "path.typ": spec as path-spec
#import "../stat/contour.typ": stat-contour

/// Contour-line layer: marching-squares iso-lines over a regular `(x, y, z)`
/// grid. Pair with a continuous colour scale on `_level` to shade by height.
///
/// `bins`, `binwidth`, and `breaks` control level placement (precedence
/// `breaks` > `binwidth` > `bins`).
///
/// \@category Geoms
/// \@subcategory Contours
/// \@stability stable
///
/// \@param mapping Layer-specific aesthetic mapping built with \@aes. Must map `x`, `y`, and `z`.
///
/// \@param data Layer-specific dataset, or a function applied to the plot data returning the layer frame. Falls back to the plot data when `none`.
///
/// \@param bins Target contour-level count.
///
/// \@param binwidth Fixed step between levels. Overrides `bins`.
///
/// \@param breaks Explicit array of contour levels. Overrides `bins` and `binwidth`.
///
/// \@param stroke Line thickness.
///
/// \@param colour Fixed line colour. `auto` resolves via the colour scale.
///
/// \@param alpha Line opacity in `[0, 1]`.
///
/// \@param linetype Dash keyword.
///
/// \@param stat Statistical transform. `auto` builds the geom's default stat from the parameters above; pass a stat name or stat object to override.
///
/// \@param position Position adjustment name. Usually left at `"identity"`.
///
/// \@param key Legend glyph override built with a `draw-key-*` helper. `auto` picks the default for the geom.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer's mapping.
///
/// \@returns Layer dictionary consumed by \@plot.
///
/// \@examples Contour lines over a 30-by-30 grid sampling `sin(x) * cos(y)`.
/// ```
/// //| alt: "Contour lines over x and y from -3 to 3 tracing iso-levels of the field sin(x) * cos(y) with ten levels."
/// #let n = 30
/// #let d = ()
/// #for i in range(n) { for j in range(n) {
///   let x = -3 + 6 * i / (n - 1)
///   let y = -3 + 6 * j / (n - 1)
///   d.push((x: x, y: y, z: calc.sin(x) * calc.cos(y)))
/// } }
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y", z: "z"),
///   layers: (geom-contour(bins: 10),),
///   width: 11cm,
///   height: 7cm,
/// )
/// ```
///
/// \@see \@stat-contour, \@geom-bin-2d
#let geom-contour(
  mapping: none,
  data: none,
  bins: 10,
  binwidth: none,
  breaks: auto,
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
  let scope = args.named().at("_scope", default: "geom-contour")
  assert-position(scope, position)
  assert-alpha(scope, alpha)
  assert-linetype(scope, linetype)
  make-layer(
    "path",
    scope: scope,
    mapping: mapping,
    data: data,
    params: (
      stroke: stroke,
      stroke-fallback: 0.6pt,
      colour: colour,
      alpha: alpha,
      linetype: linetype,
    )
      + split-aes-params(scope, args, path-spec.reads),
    stat: if stat == auto {
      check-level-params(scope, bins, binwidth, breaks)
      stat-contour(bins: bins, binwidth: binwidth, breaks: breaks)
    } else { stat },
    position: position,
    key: key,
    inherit-aes: inherit-aes,
  )
}
