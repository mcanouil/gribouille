// Atelier - Typst data
// The data of the document, as `atelier-typst.lua` writes it: the preset,
// the Atelier colour tokens of `palette.lua` for the scheme, the names of the
// common tokens that give the other Atelier tokens, the highlighting colours,
// the fonts of the preset, the five report switches, the authors,
// the workshop motif and the logo.
// No colour value is written in a partial; every colour comes from here or
// from `kit-tokens`.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

$atelier-typst-data$

// Answer the colour of a token.
// - name: name of the token, as `palette.lua` names it.
#let atelier-colour(name) = if name in atelier-kit-names {
  kit-surface-at(atelier-kit-names.at(name))
} else {
  atelier-tokens.at(name)
}
