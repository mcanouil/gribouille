///! Vertical line from `ymin` to `ymax` with horizontal caps at each `x`.

#import "../position/apply.typ": assert-position
#import "../utils/errors.typ": assert-alpha, assert-linetype
#import "../layer.typ": make-layer, split-aes-params
#import "errorbar-draw.typ": _draw-errorbar-axis

#let spec = (
  reads: ("x", "ymin", "ymax", "colour", "alpha", "linewidth", "linetype"),
  extents: none,
)

/// Errorbar layer: vertical range with a horizontal cap at each end.
///
/// Mapping must provide `x`, `ymin`, `ymax`. The `width` parameter sets the
/// cap span in x data units for continuous x, and as a fraction of the
/// per-category slot width for discrete x.
///
/// Under \@coord-radial a bar that sweeps theta follows the polar grid as an
/// arc, with each cap pointing at the centre.
/// A bar that runs along the radius has caps that are arcs.
/// A number for `width` sets the cap span as on a Cartesian panel.
/// A length sets a straight cap of that span.
///
/// \@category Geoms
/// \@subcategory Intervals and errors
/// \@stability stable
///
/// \@param mapping Layer-specific aesthetic mapping built with \@aes. Must map `x`, `ymin`, `ymax`.
///
/// \@param data Layer-specific dataset, or a function applied to the plot data returning the layer frame. Falls back to the plot data when `none`.
///
/// \@param width Cap span. A Typst length sets the cap span directly in panel units; a number is interpreted as x data units for continuous x and a fraction of the slot width for discrete x.
///
/// \@param stroke Line thickness (a Typst length).
///
/// \@param colour Fixed line colour. `auto` resolves via the colour scale.
///
/// \@param alpha Line opacity in `[0, 1]`.
///
/// \@param linetype Dash keyword (e.g., `"solid"`, `"dashed"`). `auto` honours the linetype scale.
///
/// \@param stat Statistical transform name. Usually `"identity"`.
///
/// \@param position Position adjustment name. Defaults to `"identity"`; use `"dodge"` to offset groups within each x slot (no-op when `width` is a Typst length).
///
/// \@param key Legend glyph override built with a `draw-key-*` helper. `auto` picks the default for the geom.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer's mapping.
///
/// \@returns Layer dictionary consumed by \@plot.
///
/// \@examples Vertical error bars with default cap span.
/// ```
/// //| alt: "Vertical errorbars at x = 1 to 5 spanning lo to hi with horizontal caps at each end indicating uncertainty."
/// #let d = range(1, 6).map(i => (
///   x: i,
///   lo: i - 0.5,
///   hi: i + 0.5,
/// ))
/// #plot(
///   data: d,
///   mapping: aes(x: "x", ymin: "lo", ymax: "hi"),
///   layers: (geom-errorbar(width: 0.4),),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@examples Combine with \@geom-point at the central estimate to convey the
/// uncertainty around it.
/// ```
/// //| alt: "Vertical errorbars at x = 1 to 5 from lo to hi overlaid with circular markers at the central y estimate."
/// #let d = range(1, 6).map(i => (
///   x: i, y: i, lo: i - 0.5, hi: i + 0.5,
/// ))
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y", ymin: "lo", ymax: "hi"),
///   layers: (
///     geom-errorbar(width: 0.3),
///     geom-point(size: 3pt),
///   ),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@see \@geom-linerange, \@geom-pointrange, \@geom-crossbar
#let geom-errorbar(
  mapping: none,
  data: none,
  width: 0.4,
  stroke: auto,
  colour: auto,
  alpha: auto,
  linetype: auto,
  stat: "identity",
  position: "identity",
  key: auto,
  inherit-aes: true,
  ..args,
) = {
  let scope = args.named().at("_scope", default: "geom-errorbar")
  assert-position(scope, position)
  assert-alpha(scope, alpha)
  assert-linetype(scope, linetype)
  make-layer(
    "errorbar",
    scope: scope,
    mapping: mapping,
    data: data,
    params: (
      width: width,
      stroke: stroke,
      colour: colour,
      alpha: alpha,
      linetype: linetype,
    )
      + split-aes-params(scope, args, spec.reads),
    stat: stat,
    position: position,
    key: key,
    inherit-aes: inherit-aes,
  )
}

#let draw(layer, ctx) = {
  _draw-errorbar-axis(layer, ctx, "y", layer.params.width)
}
