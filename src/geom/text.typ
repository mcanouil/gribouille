///! Text labels at `(x, y)` positions.
///!
///! The label string comes from the `label` aesthetic. For a boxed variant
///! with a fill and border, use \@geom-label.

#import "../position/apply.typ": assert-position
#import "../utils/errors.typ": assert-alpha, assert-anchor, assert-paint
#import "../deps.typ": cetz
#import "../effects.typ": halo-paint
#import "../layer.typ": make-layer, split-aes-params
#import "../utils/arrow.typ": assert-arrow
#import "../utils/aes-resolve.typ": resolve-channel
#import "label-draw.typ": draw-segment, prepare-draw, row-centre
#import "../utils/typst-markup.typ": eval-as-markup
#import "../theme/theme.typ": (
  resolve-geom-colour, resolve-geom-defaults, resolve-geom-font,
)

#let spec = (
  reads: ("x", "y", "label", "colour", "alpha", "size", "nudge-x", "nudge-y"),
  extents: none,
)

/// Text label layer reading strings from the `label` aesthetic.
///
/// One text block is drawn per row at the mapped `(x, y)`. Offsets are mapped
/// via the `nudge-x` and `nudge-y` aesthetics: a number shifts in data units
/// on a continuous scale and in level units on a discrete one, a Typst length
/// shifts in canvas units. Under \@coord-flip, `nudge-x` still moves along
/// the user's x axis and `nudge-y` along the user's y axis, for both kinds of
/// offset. Setting `segment: true` draws a
/// connector back to the anchor point, routed to avoid the other labels of
/// the same layer.
///
/// \@category Geoms
/// \@subcategory Text and annotations
/// \@stability stable
///
/// \@param mapping Layer-specific aesthetic mapping built with \@aes. Must map `x`, `y`, and `label`. May map `nudge-x` and `nudge-y` for per-row offsets, in data units on a continuous scale and in level units on a discrete one.
///
/// \@param data Layer-specific dataset, or a function applied to the plot data returning the layer frame. Falls back to the plot data when `none`.
///
/// \@param size Text size (a Typst length).
///
/// \@param colour Fixed text colour. `auto` inherits the theme `ink`. Used when no colour mapping is active.
///
/// \@param font Label font family. `auto` uses the theme `text` font, then the document font.
///
/// \@param alpha Text opacity in `[0, 1]`. `auto` honours any mapped alpha aesthetic.
///
/// \@param anchor CeTZ anchor (e.g., `"center"`, `"west"`) controlling placement.
///
/// \@param angle Rotation applied to each label (a Typst angle, e.g., `45deg`). Positive angles rotate anticlockwise about the anchor.
///
/// \@param segment Draw a connector from each label back to its anchor point. When `true`, the connector is routed to avoid the AABBs of other labels of the same layer; the connector is dropped when no L-bend clears the obstacles.
///
/// \@param segment-colour Connector paint. `auto` inherits the theme `ink`.
///
/// \@param segment-stroke Connector thickness (a Typst length).
///
/// \@param min-segment-length Connectors shorter than this distance (canvas units, 1 = 1cm) are suppressed to avoid tiny stubs.
///
/// \@param arrow Arrowhead spec built with \@arrow, drawn on the connector. `ends: "last"` (the default) marks the anchor end, `ends: "first"` the label end. `none` draws a plain connector.
///
/// \@param box-padding Extra cm padding added around each measured label box when routing connectors and clipping to the label edge.
///
/// \@param repel Repel labels off each other (and off their anchor points) via an iterative force-based layout, ggrepel-style. Each label starts at its nudged position, so `nudge-x` and `nudge-y` still apply. Pair with `segment: true` to keep the visual link to each anchor. A repelled label stays inside the panel when the panel clips its geoms. The bound uses the measured label box plus `box-padding`, centred on its position, so a larger `box-padding` also moves labels in from the edge, and a label with another `anchor` or an `angle` can still reach past it. A label wider or taller than the panel sits on the middle of the panel on that axis.
///
/// \@param point-padding Minimum clearance (cm) between a label and any anchor point when `repel` is on.
///
/// \@param max-iter Maximum number of repulsion iterations.
///
/// \@param force-pull Strength of the spring pull that keeps each label near its nudged position, or near its anchor without a nudge.
///
/// \@param force-push Strength of the repulsion between overlapping labels.
///
/// \@param force-segment Strength of the penalty that pushes a label off another label's connector path.
///
/// \@param seed Random seed for the small initial jitter applied to coincident anchors. Same seed produces the same layout.
///
/// \@param stat Statistical transform name. Usually `"identity"`.
///
/// \@param position Position adjustment name. Usually `"identity"`; pass `"nudge"` to shift labels off their points, or `position-stack(vjust: 0.5)` to centre them in stacked segments.
///
/// \@param key Legend glyph override built with a `draw-key-*` helper. `auto` picks the default for the geom.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer's mapping.
///
/// \@returns Layer dictionary consumed by \@plot.
///
/// \@examples Labels nudged above their points via `nudge-y`.
/// ```
/// //| alt: "Three point markers at (x, y) with plain text labels (a, b, c) nudged above each point via a vertical offset."
/// #let d = (
///   (x: 1, y: 2, name: "a"),
///   (x: 2, y: 4, name: "b"),
///   (x: 3, y: 3, name: "c"),
/// )
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y", label: "name"),
///   layers: (
///     geom-point(size: 2pt),
///     geom-text(mapping: aes(nudge-y: 0.2cm)),
///   ),
///   scales: scales(y: scale-continuous(expand: 15%)),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@examples Per-row offsets via `nudge-x`/`nudge-y` plus connectors back
/// to each anchor.
/// ```
/// //| alt: "Three points with text labels shifted by per-row offsets and connected back to their anchor by thin segments."
/// #let d = (
///   (x: 1, y: 2, name: "a", nx: 0.5, ny: 0.4),
///   (x: 2, y: 4, name: "b", nx: -0.4, ny: 0.5),
///   (x: 3, y: 3, name: "c", nx: 0.4, ny: -0.4),
/// )
/// #plot(
///   data: d,
///   mapping: aes(x: "x", y: "y", label: "name", nudge-x: "nx", nudge-y: "ny"),
///   layers: (
///     geom-point(size: 2pt),
///     geom-text(segment: true),
///   ),
///   scales: scales(x: scale-continuous(expand: 40%), y: scale-continuous(expand: 40%)),
///   width: 10cm,
///   height: 6cm,
/// )
/// ```
///
/// \@see \@geom-label, \@aes
#let geom-text(
  mapping: none,
  data: none,
  size: 8pt,
  colour: auto,
  font: auto,
  alpha: auto,
  anchor: "center",
  angle: 0deg,
  segment: false,
  segment-colour: auto,
  segment-stroke: 0.4pt,
  min-segment-length: 0.05,
  arrow: none,
  box-padding: 0.05,
  repel: false,
  point-padding: 0.05,
  max-iter: 100,
  force-pull: 0.1,
  force-push: 0.2,
  force-segment: 0.3,
  seed: 0,
  stat: "identity",
  position: "identity",
  key: auto,
  inherit-aes: true,
  ..args,
) = {
  let scope = args.named().at("_scope", default: "geom-text")
  assert-position(scope, position)
  assert-alpha(scope, alpha)
  if segment-colour != auto {
    assert-paint(scope, "segment-colour", segment-colour)
  }
  assert-anchor(scope, anchor)
  assert-arrow(scope, arrow)
  make-layer(
    "text",
    scope: scope,
    mapping: mapping,
    data: data,
    params: (
      size: size,
      colour: colour,
      font: font,
      alpha: alpha,
      anchor: anchor,
      angle: angle,
      segment: segment,
      segment-colour: segment-colour,
      segment-stroke: segment-stroke,
      min-segment-length: min-segment-length,
      arrow: arrow,
      box-padding: box-padding,
      repel: repel,
      point-padding: point-padding,
      max-iter: max-iter,
      force-pull: force-pull,
      force-push: force-push,
      force-segment: force-segment,
      seed: seed,
    )
      + split-aes-params(scope, args, spec.reads),
    stat: stat,
    position: position,
    key: key,
    inherit-aes: inherit-aes,
  )
}

#let draw(layer, ctx) = {
  let mapping = (ctx.resolve-mapping)(layer)
  let data = (ctx.resolve-data)(layer)
  if mapping == none or mapping.at("x", default: none) == none { return }
  if mapping.at("y", default: none) == none { return }
  let const-label = layer.params.at("label", default: none)
  let use-const = const-label != none
  let label-col = mapping.at("label", default: none)
  if not use-const and label-col == none { return }
  let x-trained = ctx.trained.at("x", default: none)
  let y-trained = ctx.trained.at("y", default: none)
  if x-trained == none or y-trained == none { return }

  let g-defaults = resolve-geom-defaults(ctx.theme)
  let theme-colour = resolve-geom-colour(g-defaults)
  // Per-call `font` wins; `auto`/`none` falls back to the theme default. A
  // `none` outcome keeps the document font by omitting the `text(font: ...)` arg.
  let font-pick = resolve-geom-font(layer.params.font, g-defaults.font)
  let font-args = if font-pick != none { (font: font-pick) } else { (:) }
  let label-typst = layer
    .at("typst-marks", default: (:))
    .at("label", default: false)
  let state = prepare-draw(layer, ctx, mapping, data, theme-colour)
  let halo = layer.at("halo", default: none)
  let halo-colour = if halo != none { halo-paint(halo, ctx.theme) }

  for (idx, row) in data.enumerate() {
    let centre = row-centre(state, ctx, mapping, idx, row)
    if centre == none { continue }
    let label = if use-const { const-label } else {
      row.at(label-col, default: none)
    }
    if label == none { continue }
    if label-typst { label = eval-as-markup(label) }
    let colour = resolve-channel(
      "colour",
      layer.params,
      mapping,
      ctx,
      row,
      theme-colour,
    )
    let text-size = resolve-channel(
      "size",
      layer.params,
      mapping,
      ctx,
      row,
      layer.params.size,
    )
    if state.segment-on {
      draw-segment(idx, state.placements.at(idx), state.aabbs, state.seg-cfg)
    }
    if halo != none {
      cetz.draw.content(
        centre,
        text(
          size: text-size,
          fill: halo-colour,
          stroke: (
            paint: halo-colour,
            thickness: 2 * halo.width,
            join: "round",
          ),
          ..font-args,
        )[#label],
        anchor: layer.params.anchor,
        angle: layer.params.angle,
      )
    }
    cetz.draw.content(
      centre,
      text(size: text-size, fill: colour, ..font-args)[#label],
      anchor: layer.params.anchor,
      angle: layer.params.angle,
    )
  }
}
