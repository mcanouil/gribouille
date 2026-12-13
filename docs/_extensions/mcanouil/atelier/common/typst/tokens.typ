// Typst tokens
// Colour tokens, scheme and preset of the document, as the Lua glue writes
// them in the `kit-tokens`, `kit-scheme` and `kit-preset` metadata. No colour
// value is written here.
//
// @license MIT
// @copyright 2026 Mickaël Canouil
// @author Mickaël Canouil

#let kit-tokens = $if(kit-tokens)$(
$for(kit-tokens/pairs)$
  $it.key$: rgb("#$it.value$"),
$endfor$
)$else$(:)$endif$
#let kit-scheme = "$if(kit-scheme)$$kit-scheme$$else$light$endif$"
#let kit-preset = "$kit-preset$"

// Answer the colour of a token.
// - name: token name, for example "paper".
#let kit-surface-at(name) = {
  assert(name in kit-tokens, message: "unknown colour token \"" + name + "\"; the glue writes " + repr(kit-tokens.keys()) + ".")
  kit-tokens.at(name)
}
