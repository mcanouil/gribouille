///! Horizontal reference line(s) at given y intercepts.
///!
///! Works only with a continuous y scale. `yintercept` accepts a single value
///! or an array for drawing multiple reference lines at once.
///! Under \@coord-flip the line is drawn as a vertical reference at the same
///! data value because the y axis becomes the rendered horizontal axis.

#import "../utils/errors.typ": assert-alpha, assert-linetype
#import "../layer.typ": make-layer, split-aes-params
#import "ref-line.typ": _draw-axis-lines

#let spec = (
  reads: ("yintercept", "colour", "alpha", "linewidth", "linetype"),
  extents: none,
)

/// Horizontal reference line at one or more y intercepts.
///
/// `yintercept` can be a scalar or an array drawing one line per value. To
/// drive the lines from data instead, bind `yintercept` (and optionally
/// `colour`, `alpha`, `linewidth`, `linetype`) through \@aes and pass `data`;
/// one line is then drawn per row, with aesthetics resolved per row.
///
/// \@category Geoms
/// \@subcategory Reference lines
/// \@stability stable
///
/// \@param mapping Aesthetic mapping built with \@aes. Bind `yintercept` to a column to draw a data-driven line per row.
///
/// \@param data Layer-specific dataset for the mapped `yintercept` column, or `none`.
///
/// \@param yintercept Scalar or array of y values at which to draw horizontal lines, used when `yintercept` is not mapped. Values may be numeric or ISO-8601 date/datetime/time strings when a temporal y scale is active.
///
/// \@param colour Line colour. `auto` inherits the theme `ink`.
///
/// \@param stroke Line thickness (a Typst length).
///
/// \@param alpha Line opacity in `[0, 1]`.
///
/// \@param linetype Dash keyword (e.g., `"solid"`, `"dashed"`). `auto` honours the linetype scale.
///
/// \@param key Legend glyph override built with a `draw-key-*` helper. `auto` picks the default for the geom.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer's mapping. Defaults to `false`.
///
/// \@returns Layer dictionary consumed by \@plot.
///
/// \@examples Single horizontal reference line at `y = 5`.
/// ```
/// //| alt: "Scatter of x against y = x + 2 overlaid with a red horizontal reference line at y = 5."
/// #let d = range(0, 10).map(i => (x: i, y: i + 2))
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y"),
///   layers: (
///     geom-point(size: 2pt),
///     geom-hline(yintercept: 5, colour: rgb("#cc0000")),
///   ),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@examples Pass an array of intercepts to draw several reference lines at
/// once.
/// ```
/// //| alt: "Scatter of x against y = x + 2 overlaid with three grey horizontal reference lines at y = 3, 6 and 9."
/// #let d = range(0, 10).map(i => (x: i, y: i + 2))
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y"),
///   layers: (
///     geom-point(size: 2pt),
///     geom-hline(yintercept: (3, 6, 9), colour: rgb("#888888")),
///   ),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@examples Drive reference lines from data: bind `yintercept` and `colour`
/// through \@aes so each threshold row draws its own coloured line.
/// ```
/// //| alt: "Scatter of x against y = x + 2 overlaid with two horizontal reference lines at y = 4 and 8 coloured by threshold level."
/// #let d = range(0, 10).map(i => (x: i, y: i + 2))
/// #let thresholds = ((at: 4, lvl: "low"), (at: 8, lvl: "high"))
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y"),
///   layers: (
///     geom-point(size: 2pt),
///     geom-hline(mapping: aes(yintercept: "at", colour: "lvl"), data: thresholds),
///   ),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@see \@geom-vline, \@geom-abline
#let geom-hline(
  mapping: none,
  data: none,
  yintercept: none,
  stroke: auto,
  colour: auto,
  alpha: auto,
  linetype: auto,
  key: auto,
  inherit-aes: false,
  ..args,
) = {
  let scope = args.named().at("_scope", default: "geom-hline")
  assert-alpha(scope, alpha)
  assert-linetype(scope, linetype)
  make-layer(
    "hline",
    scope: scope,
    mapping: mapping,
    data: data,
    params: (
      yintercept: yintercept,
      colour: colour,
      stroke: stroke,
      alpha: alpha,
      linetype: linetype,
    )
      + split-aes-params(scope, args, spec.reads),
    key: key,
    inherit-aes: inherit-aes,
  )
}

#let draw(layer, ctx) = {
  _draw-axis-lines(layer.params.yintercept, "y", layer, ctx)
}
