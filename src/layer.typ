///! Layer record helpers and default stat and position wiring.
///!
///! Every `geom-*` constructor returns the dict shape this module builds.
///! Centralising it here keeps the record's keys discoverable in one place
///! and stops drift between geoms when fields are added or renamed.

#import "utils/errors.typ": (
  assert-paint, assert-stroke-param, fail, fail-enum, fail-type,
)
#import "utils/types.typ": level-key, split-stroke-shorthand

// Panic unless a `colour` or `fill` constant is a paint; `auto` stays unset.
#let assert-paint-constant(scope, key, value) = {
  if key in ("colour", "fill") and value != auto {
    assert-paint(scope, key, value)
  }
}

/// Collect a geom's trailing `..args` into a constant-aesthetic param dict.
///
/// \@internal
/// Geoms forward their `..args` here so an aesthetic the geom reads can be
/// pinned as a constant directly on the geom (e.g. `geom-label(nudge-x: 0.5)`),
/// matching the param-first precedence the scale channels already enjoy. A
/// declared parameter binds before `..args`, so this only ever captures keys
/// the geom does not name. A positional arg, or a key the geom does not read,
/// is a user error.
///
/// \@param scope Geom name used in error messages (e.g. `"geom-label"`). A `_scope` named argument in `args` replaces it, so a wrapper such as \@annotate reports under its own name.
///
/// \@param args The geom's captured `arguments` value.
///
/// \@param keys The mapping keys the geom reads: `spec.reads` of the draw
///   module that renders the layer.
///
/// \@returns Dict of aesthetic key to constant value, to merge into `params`.
#let split-aes-params(scope, args, keys) = {
  let named = args.named()
  let scope = named.remove("_scope", default: scope)
  if args.pos().len() != 0 {
    fail(
      scope,
      "positional arguments are not supported",
      hint: "Pass aesthetic constants as named arguments.",
    )
  }
  let aes-params = (:)
  for (key, value) in named.pairs() {
    if key in keys {
      assert-paint-constant(scope, key, value)
      aes-params.insert(key, value)
    } else if keys.len() == 0 {
      fail(
        scope,
        "takes no aesthetic constants; got " + repr(key),
        hint: "Remove the argument, or map the key in aes() if it is an aesthetic.",
      )
    } else {
      fail-enum(
        scope,
        "argument",
        key,
        keys,
        hint: "Pass geom knobs as declared parameters; only the aesthetics this geom draws may be set as constants.",
      )
    }
  }
  aes-params
}

/// Build a layer record consumed by `plot()`.
///
/// \@internal
/// \@param geom Renderer dispatch key (e.g., `"point"`, `"col"`, `"line"`).
///
/// \@param mapping Layer-specific aesthetic mapping, or `none` to inherit.
///
/// \@param data Layer-specific data array, or `none` to inherit.
///
/// \@param params Geom-specific parameter dict (fixed aesthetics, knobs).
///
/// \@param stat Stat name or stat-object selecting the pre-render transform.
///
/// \@param position Position-adjustment name or position-object.
///
/// \@param key Legend-glyph override; `auto` falls back to the geom's default.
///
/// \@param inherit-aes Whether to merge the plot-level mapping into this layer.
///
/// \@param clip Whether the layer's marks are clipped to the panel area.
///   `true` (default) follows the usual panel clip; `false` lets the marks
///   overflow the panel, set by \@annotate for deliberate out-of-panel marks.
///
/// \@param scope Public constructor name used in paint errors; `auto` uses `"geom-"` plus `geom`.
///
/// \@returns Layer dictionary consumed by `plot()`.
#let make-layer(
  geom,
  mapping: none,
  data: none,
  params: (:),
  stat: "identity",
  position: "identity",
  key: auto,
  inherit-aes: true,
  clip: true,
  scope: auto,
) = {
  let scope = if scope == auto { "geom-" + geom } else { scope }
  for name in ("colour", "fill") {
    assert-paint-constant(scope, name, params.at(name, default: auto))
  }
  assert-stroke-param(scope, params.at("stroke", default: auto))
  // Desugar a native `1.3pt + accent` stroke into the split `stroke`/`colour`
  // params the resolvers expect; other stroke forms pass through untouched.
  let params = if type(params.at("stroke", default: none)) == stroke {
    let split = split-stroke-shorthand(
      params.stroke,
      params.at("colour", default: auto),
      auto,
    )
    params + (stroke: split.stroke, colour: split.colour)
  } else { params }
  (
    kind: "layer",
    name: geom,
    mapping: mapping,
    data: data,
    params: params,
    key: key,
    stat: stat,
    position: position,
    inherit-aes: inherit-aes,
    clip: clip,
  )
}

/// Restrict a layer to the facet panels that match a filter.
///
/// The layer draws only in the panels that `where` selects, and its stat runs
/// only on the data of those panels. Free scales fit only what each panel
/// draws, so an excluded layer does not stretch the axes of a panel. Fixed
/// scales and legends train on the data of the selected panels.
/// On a plot without facets, the layer draws as usual.
///
/// \@category Facets
/// \@stability experimental
///
/// \@param layers A layer, or an array of layers. An array comes back as an
///   array: spread it into `layers:` with `..`.
///
/// \@param where A dictionary of facet variable to value, or a function.
///   A dictionary such as `(g: "a")` selects the panels whose facet variable
///   `g` has the value `"a"`. An array value such as `(g: ("a", "b"))`
///   selects any of the values, and `none` selects the panel of missing
///   values. Values compare as text, so `(g: 1)` selects the level `1`. Each
///   key must be a facet variable of the plot, and every key must match.
///   A function receives a dictionary of the panel's facet values, as text
///   (`none` for the missing panel), and returns `true` to draw the layer.
///
/// \@returns The layer, or the array of layers, tagged with `where`.
///
/// \@examples Draw a reference line in panel `a` only.
/// ```
/// //| alt: "Two scatter panels, a and b; a dashed horizontal line at y = 2 crosses panel a only."
/// #plot(
///   data: (
///     (x: 1, y: 1, g: "a"), (x: 2, y: 3, g: "a"),
///     (x: 1, y: 2, g: "b"), (x: 2, y: 1, g: "b"),
///   ),
///   mapping: aes(x: "x", y: "y"),
///   layers: (
///     geom-point(),
///     at-panel(geom-hline(yintercept: 2, linetype: "dashed"), (g: "a")),
///   ),
///   facet: facet-wrap("g"),
///   width: 10cm,
///   height: 5cm,
/// )
/// ```
///
/// \@see \@facet-wrap, \@facet-grid
#let at-panel(layers, where) = {
  let scope = "at-panel"
  if type(where) != dictionary and type(where) != function {
    fail-type(scope, "where", where, "a dictionary or a function")
  }
  let tag(layer) = {
    if type(layer) != dictionary or layer.at("kind", default: none) != "layer" {
      fail-type(scope, "layers", layer, "a layer or an array of layers")
    }
    layer.insert("at-panel", where)
    layer
  }
  if type(layers) == array { layers.map(tag) } else { tag(layers) }
}

/// Whether a layer draws in a panel.
///
/// \@internal
/// \@param layer Layer record, tagged or not by \@at-panel.
///
/// \@param values Dictionary of facet variable to the panel's level, as text,
///   or `none` for the missing panel.
///
/// \@returns `true` when the layer draws in the panel.
#let panel-matches(layer, values) = {
  let scope = "at-panel"
  let where = layer.at("at-panel", default: none)
  if where == none { return true }
  if type(where) == function {
    let drawn = where(values)
    if type(drawn) != bool {
      fail-type(scope, "where result", drawn, "a boolean")
    }
    return drawn
  }
  for (var, wanted) in where.pairs() {
    if var not in values {
      fail-enum(
        scope,
        "facet variable",
        var,
        values.keys(),
        hint: "Use the variables passed to facet-wrap() or facet-grid().",
      )
    }
    let wanted = if type(wanted) == array { wanted } else { (wanted,) }
    let got = level-key(values.at(var))
    if not wanted.any(w => level-key(w) == got) { return false }
  }
  true
}
