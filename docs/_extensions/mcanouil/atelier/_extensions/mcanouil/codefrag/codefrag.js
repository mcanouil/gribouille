/**
 * @module RevealJsCodefrag
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */

/**
 * Reveal.js Code Annotation Fragments
 *
 * Enables fragment navigation through code annotations in Reveal.js
 * presentations rendered by Quarto.
 *
 * Creates invisible fragment elements for each code annotation anchor,
 * allowing navigation through annotations using arrow keys or fragment controls.
 *
 * Configuration:
 * ```yaml
 * revealjs-codefrag:
 *   enabled: true            # default; false leaves the deck as Quarto made it
 *   patch-tooltip-overflow: true  # default; set false to keep Quarto's appendTo
 *   on-annotation-shown: myHandler  # name of a global function, window.myHandler
 * ```
 *
 * Custom annotation fragment indices:
 * ```{.r code-annotation-fragment-indices="2,4,6"}
 * library(dplyr)            # <1>
 * mtcars |>                 # <2>
 *   filter(mpg > 20)        # <3>
 * ```
 */

window.RevealJsCodefrag = function () {
  "use strict";

  // --- Selectors -----------------------------------------------------------

  const SEL_ANCHOR = ".code-annotation-anchor";
  const SEL_ORIGINAL_ANCHOR = "code:not(.fragment) > .code-annotation-anchor";
  const SEL_HIGHLIGHT_FRAGMENT = "code.fragment.has-line-highlights";
  const SEL_ANNOTATION_FRAGMENT = ".code-annotation-fragment";
  const SEL_ANNOTATED_CODE = ".code-annotation-code";

  // Guard against pathological line-number ranges (e.g. "1-999999999").
  const MAX_LINE_RANGE_SIZE = 10_000;

  // --- Helpers --------------------------------------------------------------

  /**
   * @param {string} targetCell
   * @param {string} targetAnnotation
   * @returns {string} CSS selector for the matching anchor.
   */
  function buildAnchorSelector(targetCell, targetAnnotation) {
    return `${SEL_ANCHOR}[data-target-cell="${targetCell}"][data-target-annotation="${targetAnnotation}"]`;
  }

  /**
   * @param {Element} anchor
   * @returns {boolean} True if the anchor is inside the scrolled window of its code.
   */
  function isInCodeWindow(anchor) {
    const code = anchor.closest("code");
    if (!code) return false;
    const mark = anchor.getBoundingClientRect();
    const frame = code.getBoundingClientRect();
    return mark.top >= frame.top && mark.bottom <= frame.bottom;
  }

  /**
   * Reveal.js scrolls each highlight copy to its lines, but not the original
   * code, so the anchor that the reader sees can be in any visible copy.
   * @param {ParentNode} root Element or document to search.
   * @param {string} targetCell
   * @param {string} targetAnnotation
   * @returns {Element|null} Anchor in the top visible copy (highlight copies,
   *   then the original code) that shows its line, else the anchor in the top
   *   visible copy.
   */
  function findShownAnchor(root, targetCell, targetAnnotation) {
    const selector = buildAnchorSelector(targetCell, targetAnnotation);
    const candidates = [
      ...root.querySelectorAll(`${SEL_HIGHLIGHT_FRAGMENT}.visible ${selector}`),
    ].reverse();
    const original = root.querySelector(`code:not(.fragment) > ${selector}`);
    if (original) candidates.push(original);
    return candidates.find(isInCodeWindow) ?? candidates[0] ?? null;
  }

  /**
   * @param {Object} config
   * @returns {Object} Plugin options namespace, or an empty object.
   */
  function getCodefragOptions(config) {
    return config.revealjsCodefrag ?? {};
  }

  /**
   * Read a boolean option that defaults to `true`. The schema reads the
   * string "false" as `false`, so the plugin does too. Any other value
   * reads as `true`.
   * @param {Object} config
   * @param {string} key
   * @returns {boolean}
   */
  function getSwitch(config, key) {
    const value = getCodefragOptions(config)[key];
    if (typeof value === "string") return value.toLowerCase() !== "false";
    return value !== false;
  }

  /**
   * @param {Object} config
   * @returns {boolean} True if enabled (default).
   */
  function getEnabled(config) {
    return getSwitch(config, "enabled");
  }

  /**
   * @param {Object} config
   * @returns {boolean} True when the appendTo patch should run (default).
   */
  function getPatchTooltipOverflow(config) {
    return getSwitch(config, "patch-tooltip-overflow");
  }

  /**
   * @param {Object} config
   * @returns {string|null} Name of the global function to run after an
   *   annotation shows.
   */
  function getOnAnnotationShown(config) {
    const value = getCodefragOptions(config)["on-annotation-shown"];
    const name = typeof value === "string" ? value.trim() : "";
    return name || null;
  }

  let onAnnotationShownName = null;
  let warnedMissingCallback = false;
  let patchTooltipOverflow = true;

  /**
   * Locate a non-clipping append target for an annotation tooltip.
   *
   * Returns the enclosing slide `<section>` only when at least one ancestor
   * between the anchor and the slide actually clips overflow (e.g. nested
   * `.cell`/`.column`/`code-window` wrappers). Returns `null` when no
   * ancestor clips, so callers leave Quarto's default `appendTo` in place
   * and natural layouts such as `::: {.columns}` render correctly.
   *
   * @param {Element} anchor
   * @returns {Element|null} Slide section when a clipping ancestor is found,
   *   otherwise `null`.
   */
  function findTooltipAppendTo(anchor) {
    const slide = anchor.closest("section");
    if (!slide) return null;
    let node = anchor.parentElement;
    while (node && node !== slide) {
      const style = window.getComputedStyle(node);
      if (
        style.overflowX === "hidden" ||
        style.overflowY === "hidden" ||
        style.overflow === "hidden"
      ) {
        return slide;
      }
      node = node.parentElement;
    }
    return null;
  }

  /**
   * Run the global function named by `on-annotation-shown`, swallowing any
   * exception with a console.error so a faulty hook cannot break navigation.
   * The name is looked up on each call, so a script that loads after the
   * plugin can still define the function.
   *
   * @param {Element} anchor
   * @param {Element|null} slide
   */
  function fireAnnotationShown(anchor, slide) {
    if (!onAnnotationShownName) return;
    const callback = window[onAnnotationShownName];
    if (typeof callback !== "function") {
      if (!warnedMissingCallback) {
        warnedMissingCallback = true;
        console.warn(
          `[codefrag] on-annotation-shown names "${onAnnotationShownName}", but window.${onAnnotationShownName} is not a function. Define it in a script, for example through include-in-header.`
        );
      }
      return;
    }
    try {
      callback({
        anchor,
        slide,
        targetCell: anchor.dataset.targetCell,
        targetAnnotation: anchor.dataset.targetAnnotation,
        tippy: anchor._tippy ?? null,
      });
    } catch (err) {
      console.error("[codefrag] on-annotation-shown callback threw:", err);
    }
  }

  /**
   * Parse a comma-separated index list, recording the position and raw
   * value of any token that does not parse as a finite integer.
   *
   * @param {string} str - Comma-separated indices (e.g., "1,3,5").
   * @returns {{ indices: Array<number|null>, invalid: Array<{ position: number, value: string }> }}
   */
  function parseFragmentIndices(str) {
    if (!str || typeof str !== "string") {
      return { indices: [], invalid: [] };
    }
    const parts = str.split(",");
    const indices = new Array(parts.length);
    const invalid = [];
    for (let i = 0; i < parts.length; i++) {
      const raw = parts[i].trim();
      const num = parseInt(raw, 10);
      if (!Number.isFinite(num) || String(num) !== raw) {
        indices[i] = null;
        invalid.push({ position: i, value: parts[i] });
      } else {
        indices[i] = num;
      }
    }
    return { indices, invalid };
  }

  /**
   * Emit a warning when a fragment-index list contains invalid tokens.
   *
   * @param {string} attribute - Source attribute name for the warning.
   * @param {Array<{ position: number, value: string }>} invalid - Bad tokens.
   * @param {Element} context - Element to log alongside the warning.
   */
  function warnInvalidFragmentIndices(attribute, invalid, context) {
    if (invalid.length === 0) return;
    const tokens = invalid
      .map((entry) => `position ${entry.position + 1} ("${entry.value}")`)
      .join(", ");
    console.warn(
      `[codefrag] Ignoring non-numeric ${attribute} ${invalid.length > 1 ? "tokens" : "token"}: ${tokens}.`,
      context
    );
  }

  /**
   * Parse a line-number spec into a Set of line numbers.
   * Handles single numbers ("3"), ranges ("3-5"), and
   * comma-separated combinations ("1,3-5,7").
   * @param {string} spec
   * @returns {Set<number>}
   */
  function parseLineNumbers(spec) {
    const lines = new Set();
    if (!spec || typeof spec !== "string" || spec.trim() === "") return lines;
    for (const part of spec.split(",")) {
      const trimmed = part.trim();
      const range = trimmed.split("-");
      if (range.length === 2) {
        const start = parseInt(range[0], 10);
        const end = parseInt(range[1], 10);
        if (isNaN(start) || isNaN(end)) continue;
        if (end < start || end - start + 1 > MAX_LINE_RANGE_SIZE) {
          console.warn(
            `[codefrag] Ignoring invalid or oversized line range: "${trimmed}".`
          );
          continue;
        }
        for (let i = start; i <= end; i++) lines.add(i);
      } else {
        const num = parseInt(trimmed, 10);
        if (!isNaN(num)) lines.add(num);
      }
    }
    return lines;
  }

  /**
   * @param {Set<number>} a
   * @param {Set<number>} b
   * @returns {boolean} True if the two Sets contain the same elements.
   */
  function setsEqual(a, b) {
    if (a.size !== b.size) return false;
    for (const item of a) {
      if (!b.has(item)) return false;
    }
    return true;
  }

  /**
   * @param {Set<number>} a
   * @param {Set<number>} b
   * @returns {boolean} True if `a` is non-empty and every element of `a` is in `b`.
   */
  function isSubsetOf(a, b) {
    if (a.size === 0) return false;
    if (a.size > b.size) return false;
    for (const item of a) {
      if (!b.has(item)) return false;
    }
    return true;
  }

  /**
   * Get the line-number set for an annotation from its Quarto description span.
   * @param {string} cellId
   * @param {string} annotationNumber
   * @returns {Set<number>}
   */
  function getAnnotationLineSet(cellId, annotationNumber) {
    const span = document.querySelector(
      `span[data-code-cell="${cellId}"][data-code-annotation="${annotationNumber}"]`
    );
    if (!span || !span.dataset.codeLines) return new Set();
    return parseLineNumbers(span.dataset.codeLines);
  }

  /**
   * Only called in Phase 2 (after sortAll), so all clones have valid indices.
   * @param {Element} el
   * @returns {number} The element's data-fragment-index, or 0.
   */
  function getFragmentIndex(el) {
    return parseInt(el.getAttribute("data-fragment-index"), 10) || 0;
  }

  /**
   * @param {Element} codeBlock
   * @returns {Element} The nearest .cell wrapper, or the direct parent.
   */
  function getFragmentParent(codeBlock) {
    return codeBlock.closest(".cell") || codeBlock.parentNode;
  }

  /**
   * Create a hidden annotation fragment div and append it to parentNode.
   * @param {Element} parentNode
   * @param {Element} anchor
   * @param {number} anchorIndex
   * @param {number} [fragmentIndex] - If provided, sets `data-fragment-index`.
   */
  function appendAnnotationFragment(parentNode, anchor, anchorIndex, fragmentIndex) {
    const div = document.createElement("div");
    div.className = "code-annotation-fragment fragment";
    div.dataset.targetCell = anchor.dataset.targetCell;
    div.dataset.targetAnnotation = anchor.dataset.targetAnnotation;
    div.dataset.anchorIndex = anchorIndex;
    if (fragmentIndex != null) {
      div.setAttribute("data-fragment-index", fragmentIndex);
    }
    div.style.display = "none";
    parentNode.appendChild(div);
  }

  // --- Tooltips -------------------------------------------------------------

  /**
   * Hide visible annotation tooltips on the given slide.
   * @param {Element} slide
   */
  function hideAnnotationTooltips(slide) {
    for (const anchor of slide.querySelectorAll(SEL_ANCHOR)) {
      if (anchor._tippy?.state.isVisible) anchor._tippy.hide();
    }
  }

  /**
   * Patch all annotation tooltips to append to a non-clipping ancestor.
   * Prevents overflow clipping from inner containers. No-op when the
   * `patch-tooltip-overflow` option is disabled.
   */
  function patchAnnotationTooltips() {
    if (!patchTooltipOverflow) return;
    for (const anchor of document.querySelectorAll(SEL_ANCHOR)) {
      if (!anchor._tippy) continue;
      const target = findTooltipAppendTo(anchor);
      if (target) anchor._tippy.setProps({ appendTo: target });
    }
  }

  /**
   * Show annotation tooltip for a specific anchor.
   * @param {string} targetCell
   * @param {string} targetAnnotation
   */
  function showAnnotationTooltip(targetCell, targetAnnotation) {
    const anchor = findShownAnchor(document, targetCell, targetAnnotation);
    if (!anchor) return;

    const slide = anchor.closest("section");
    const appendTarget = patchTooltipOverflow ? findTooltipAppendTo(anchor) : null;

    if (anchor._tippy) {
      // Re-patch appendTo before showing. Idempotent if already patched by
      // patchAnnotationTooltips(); corrects instances created or re-created
      // after the initial ready-event call. hideAnnotationTooltips() unmounts
      // the tooltip beforehand, so show() will remount into the slide.
      if (appendTarget) anchor._tippy.setProps({ appendTo: appendTarget });
      anchor._tippy.show();
      // Tippy creates popperInstance lazily on first mount; defer the
      // position update so it runs after the instance is available. Guard
      // against the anchor being detached (e.g. slide swap) between scheduling
      // and execution so the rAF callback never throws.
      requestAnimationFrame(() => {
        if (!anchor.isConnected) return;
        anchor._tippy?.popperInstance?.update();
      });
      fireAnnotationShown(anchor, slide);
      return;
    }

    // anchor.click() triggers Quarto's handler which creates and mounts the
    // Tippy instance synchronously inside overflow:hidden containers. Patch
    // the config and physically move the already-mounted popper DOM node to
    // the slide section (avoids triggering onHide/onShow lifecycle hooks).
    // Position is corrected in rAF after the DOM move settles.
    anchor.click();
    if (anchor._tippy && appendTarget) {
      anchor._tippy.setProps({ appendTo: appendTarget });
      const popper = anchor._tippy.popper;
      if (popper && !appendTarget.contains(popper)) {
        appendTarget.appendChild(popper);
      }
      requestAnimationFrame(() => {
        if (!anchor.isConnected) return;
        anchor._tippy?.popperInstance?.update();
      });
    }
    fireAnnotationShown(anchor, slide);
  }

  // --- Fragment creation ----------------------------------------------------

  /**
   * Set up sequential fragment triggers for annotations.
   * When no custom indices are provided, fragments are left without
   * data-fragment-index so Reveal.js assigns them by DOM order during
   * its sortAll() pass (which runs after plugin init).
   * @param {Element} parentNode
   * @param {NodeList} anchors
   * @param {Array<number|null>} [customIndices]
   */
  function setupSequentialFragments(parentNode, anchors, customIndices) {
    const anchorList = [...anchors];
    const hasCustomIndices = customIndices && customIndices.length > 0;

    if (hasCustomIndices && customIndices.length !== anchorList.length) {
      console.warn(
        `[codefrag] Code block has ${anchorList.length} annotations but ${customIndices.length} fragment indices specified.`,
        parentNode
      );
    }

    for (const [i, anchor] of anchorList.entries()) {
      const idx = hasCustomIndices ? customIndices[i] : undefined;
      appendAnnotationFragment(parentNode, anchor, i, idx);
    }
  }

  /**
   * Phase 1: Create fragment elements for sequential annotations.
   * Must run during plugin init (before Reveal.js sortAll) so
   * fragments participate in DOM-order index assignment.
   * Line-highlight code blocks are marked for deferred setup.
   */
  function createAnnotationFragments() {
    const annotatedCells = document.querySelectorAll(
      `.reveal .slides ${SEL_ANNOTATED_CODE}`
    );

    for (const codeBlock of annotatedCells) {
      if (codeBlock.dataset.annotationFragmentsCreated) continue;
      codeBlock.dataset.annotationFragmentsCreated = "true";

      // Exclude anchors inside highlight clones (duplicated via cloneNode).
      const anchors = codeBlock.querySelectorAll(SEL_ORIGINAL_ANCHOR);
      if (anchors.length === 0) continue;

      const slide = codeBlock.closest("section");
      if (!slide) continue;

      const sourceCodeDiv = codeBlock.closest("div.sourceCode");
      const hasLineHighlighting =
        codeBlock.querySelectorAll(SEL_HIGHLIGHT_FRAGMENT).length > 0;
      let customIndices = [];
      if (sourceCodeDiv) {
        const parsed = parseFragmentIndices(
          sourceCodeDiv.getAttribute("data-code-annotation-fragment-indices")
        );
        warnInvalidFragmentIndices(
          "code-annotation-fragment-indices",
          parsed.invalid,
          sourceCodeDiv
        );
        customIndices = parsed.indices;
      }

      if (hasLineHighlighting && sourceCodeDiv && customIndices.length === 0) {
        // Deferred to Phase 2: line matching determines sync vs partial.
        codeBlock.dataset.annotationSyncPending = "true";
      } else {
        setupSequentialFragments(getFragmentParent(codeBlock), anchors, customIndices);
      }

      slide.dataset.hasAnnotationFragments = "true";
    }
  }

  /**
   * Phase 2: Create annotation fragments for line-highlight code blocks.
   * Must run on ready (after Reveal.js sortAll has assigned final
   * fragment indices to highlight steps).
   *
   * Reads each highlight clone's `data-code-line-numbers` attribute
   * (set by QuartoLineHighlight during its init) and compares against
   * each annotation's `data-code-lines` from the description span.
   *
   * Annotations matched to a highlight clone share its fragment index
   * (same step). Unmatched annotations are appended after the highest
   * fragment index on the slide, one per new step, to avoid colliding
   * with other fragments. Highlight-clone indices (set by Quarto's
   * line-highlight plugin and/or Reveal.js sortAll) are never rewritten.
   */
  function setupLineHighlightAnnotations() {
    const pendingBlocks = document.querySelectorAll(
      `${SEL_ANNOTATED_CODE}[data-annotation-sync-pending="true"]`
    );

    for (const codeBlock of pendingBlocks) {
      delete codeBlock.dataset.annotationSyncPending;

      const anchors = codeBlock.querySelectorAll(SEL_ORIGINAL_ANCHOR);
      if (anchors.length === 0) continue;

      const sourceCodeDiv = codeBlock.closest("div.sourceCode");
      if (!sourceCodeDiv) continue;

      const parentNode = getFragmentParent(codeBlock);

      const highlightFragments = [
        ...codeBlock.querySelectorAll(SEL_HIGHLIGHT_FRAGMENT),
      ];
      if (highlightFragments.length === 0) continue;

      highlightFragments.sort((a, b) => getFragmentIndex(a) - getFragmentIndex(b));

      const anchorList = [...anchors];

      // QuartoLineHighlight removes data-code-line-numbers from
      // div.sourceCode and sets it individually on each clone.
      const fragmentLineSets = highlightFragments.map((frag) =>
        parseLineNumbers(frag.getAttribute("data-code-line-numbers") || "")
      );

      const cellId = sourceCodeDiv.id;
      const annotationLineSets = anchorList.map((anchor) =>
        getAnnotationLineSet(cellId, anchor.dataset.targetAnnotation)
      );

      // Match each highlight fragment with an annotation. Pass 1 requires
      // exact line-set equality; pass 2 accepts an annotation whose lines
      // are a subset of the highlight's lines (e.g., a single-line
      // annotation inside a multi-line highlight range).
      const highlightMatch = new Array(highlightFragments.length).fill(-1);
      const annotationMatch = new Array(anchorList.length).fill(-1);

      for (let h = 0; h < fragmentLineSets.length; h++) {
        if (fragmentLineSets[h].size === 0) continue;
        for (let a = 0; a < annotationLineSets.length; a++) {
          if (annotationMatch[a] !== -1) continue;
          if (setsEqual(fragmentLineSets[h], annotationLineSets[a])) {
            highlightMatch[h] = a;
            annotationMatch[a] = h;
            break;
          }
        }
      }

      for (let h = 0; h < fragmentLineSets.length; h++) {
        if (highlightMatch[h] !== -1) continue;
        if (fragmentLineSets[h].size === 0) continue;
        for (let a = 0; a < annotationLineSets.length; a++) {
          if (annotationMatch[a] !== -1) continue;
          if (isSubsetOf(annotationLineSets[a], fragmentLineSets[h])) {
            highlightMatch[h] = a;
            annotationMatch[a] = h;
            break;
          }
        }
      }

      // Check whether the original code (step 0, non-fragment)
      // matches any unmatched annotation. That annotation is shown
      // with the initial highlight state rather than as a fragment.
      const originalCode = codeBlock.querySelector("code:not(.fragment)");
      const step0Lines = parseLineNumbers(
        originalCode?.getAttribute("data-code-line-numbers") || ""
      );
      const step0Matched = new Set();

      if (step0Lines.size > 0) {
        let step0Annotation = -1;
        for (let a = 0; a < anchorList.length; a++) {
          if (annotationMatch[a] !== -1) continue;
          if (setsEqual(step0Lines, annotationLineSets[a])) {
            step0Annotation = a;
            break;
          }
        }
        if (step0Annotation === -1) {
          for (let a = 0; a < anchorList.length; a++) {
            if (annotationMatch[a] !== -1) continue;
            if (isSubsetOf(annotationLineSets[a], step0Lines)) {
              step0Annotation = a;
              break;
            }
          }
        }
        if (step0Annotation !== -1) {
          step0Matched.add(step0Annotation);
          codeBlock.dataset.step0Cell = cellId;
          codeBlock.dataset.step0Annotation =
            anchorList[step0Annotation].dataset.targetAnnotation;
        }
      }

      // Attach matched annotations at their highlight's existing index.
      for (let h = 0; h < highlightFragments.length; h++) {
        const a = highlightMatch[h];
        if (a === -1) continue;
        const sharedIndex = getFragmentIndex(highlightFragments[h]);
        appendAnnotationFragment(parentNode, anchorList[a], a, sharedIndex);
      }

      // Avoid colliding with non-annotation fragments above the last highlight clone.
      const slide = codeBlock.closest("section") ?? codeBlock;
      let maxSlideIndex = -1;
      for (const frag of slide.querySelectorAll(
        ".fragment[data-fragment-index]"
      )) {
        const idx = getFragmentIndex(frag);
        if (idx > maxSlideIndex) maxSlideIndex = idx;
      }
      let currentIndex = maxSlideIndex + 1;
      for (let a = 0; a < anchorList.length; a++) {
        if (annotationMatch[a] !== -1 || step0Matched.has(a)) continue;
        appendAnnotationFragment(parentNode, anchorList[a], a, currentIndex);
        currentIndex++;
      }
    }
  }

  // --- Tooltip events -------------------------------------------------------

  let pendingTooltipUpdate = null;

  /**
   * Schedule a deferred tooltip update for a slide.
   * Uses requestAnimationFrame so that when multiple fragments share
   * the same data-fragment-index, all shown/hidden events settle
   * before the tooltip state is resolved.
   * @param {Element} slide
   */
  function scheduleTooltipUpdate(slide) {
    if (pendingTooltipUpdate) cancelAnimationFrame(pendingTooltipUpdate);
    pendingTooltipUpdate = requestAnimationFrame(() => {
      pendingTooltipUpdate = null;
      hideAnnotationTooltips(slide);

      const current = slide.querySelectorAll(
        `${SEL_ANNOTATION_FRAGMENT}.current-fragment`
      );
      if (current.length > 0) {
        const last = current[current.length - 1];
        showAnnotationTooltip(
          last.dataset.targetCell,
          last.dataset.targetAnnotation
        );
        return;
      }

      // No current annotation fragment: check for step-0 annotations
      // (initial highlight state matches an annotation, no clone visible).
      for (const block of slide.querySelectorAll(
        `${SEL_ANNOTATED_CODE}[data-step0-cell]`
      )) {
        const visibleClones = block.querySelectorAll(
          `${SEL_HIGHLIGHT_FRAGMENT}.visible`
        );
        if (visibleClones.length === 0) {
          showAnnotationTooltip(
            block.dataset.step0Cell,
            block.dataset.step0Annotation
          );
        }
      }
    });
  }

  /**
   * Handle fragment shown/hidden events.
   * Triggers tooltip update for any fragment change on slides that
   * have annotation fragments, so tooltips hide correctly when a
   * non-annotation fragment follows the last annotation.
   * @param {Object} event
   */
  function onFragmentChanged(event) {
    const slide = (event.fragment || event.fragments?.[0])?.closest("section");
    if (!slide || !slide.dataset.hasAnnotationFragments) return;
    scheduleTooltipUpdate(slide);
  }

  /**
   * Handle slide changed events.
   * Restores the tooltip for the current annotation fragment on the
   * new slide (fixes backward navigation where Reveal.js enters at
   * max fragment state without firing fragmentshown events).
   * @param {Object} event
   */
  function onSlideChanged(event) {
    if (event.previousSlide?.dataset.hasAnnotationFragments) {
      hideAnnotationTooltips(event.previousSlide);
    }
    const slide = event.currentSlide;
    if (slide?.dataset.hasAnnotationFragments) scheduleTooltipUpdate(slide);
  }

  // --- PDF export -----------------------------------------------------------

  /**
   * Collect annotation fragment steps for a slide, sorted by fragment index.
   * Returns an array of objects: { index, targetCell, targetAnnotation }.
   * When multiple annotation fragments share the same index (sync mode),
   * only one entry per index is returned (the last one by DOM order).
   * @param {Element} slide
   * @returns {Array<{index: number, targetCell: string, targetAnnotation: string}>}
   */
  function getAnnotationSteps(slide) {
    const fragments = slide.querySelectorAll(SEL_ANNOTATION_FRAGMENT);
    if (fragments.length === 0) return [];

    const byIndex = new Map();
    for (const frag of fragments) {
      const index = getFragmentIndex(frag);
      byIndex.set(index, {
        index,
        targetCell: frag.dataset.targetCell,
        targetAnnotation: frag.dataset.targetAnnotation,
      });
    }

    return [...byIndex.values()].sort((a, b) => a.index - b.index);
  }

  /**
   * Set fragment visibility state on a cloned page element.
   * All fragments with index <= upToIndex become visible.
   * The fragment at exactly atIndex becomes current-fragment.
   * @param {Element} page
   * @param {number} upToIndex
   * @param {number} atIndex
   */
  function setFragmentState(page, upToIndex, atIndex) {
    const allFragments = page.querySelectorAll(".fragment[data-fragment-index]");
    for (const frag of allFragments) {
      const idx = getFragmentIndex(frag);
      frag.classList.remove("visible", "current-fragment");
      if (idx <= upToIndex) {
        frag.classList.add("visible");
        if (idx === atIndex) {
          frag.classList.add("current-fragment");
        }
      }
    }
  }

  /**
   * Show annotation tooltip on a PDF page by creating a tippy instance
   * on the cloned anchor (cloneNode does not copy JS state).
   * @param {Element} page
   * @param {string} targetCell
   * @param {string} targetAnnotation
   */
  function showPdfAnnotation(page, targetCell, targetAnnotation) {
    if (typeof window.tippy !== "function") return;

    const anchor = findShownAnchor(page, targetCell, targetAnnotation);
    if (!anchor) return;

    // Find the annotation content from the description list on this page.
    const dl = page.querySelector("dl.code-annotation-container-grid");
    if (!dl) return;

    const dt = dl.querySelector(
      `dt[data-target-cell="${targetCell}"][data-target-annotation="${targetAnnotation}"]`
    );
    const dd = dt ? dt.nextElementSibling : null;
    if (!dd || dd.tagName !== "DD") return;

    const tipContent = dd.cloneNode(true);
    tipContent.classList.add("code-annotation-tip-content");

    // Destroy any existing instance (e.g. on the original, non-cloned page).
    if (anchor._tippy) anchor._tippy.destroy();

    const appendTarget = page.closest(".pdf-page") || anchor.closest("section") || page;
    window.tippy(anchor, {
      allowHTML: true,
      content: tipContent.outerHTML,
      maxWidth: 300,
      arrow: true,
      trigger: "manual",
      showOnCreate: true,
      hideOnClick: false,
      appendTo: appendTarget,
      interactive: false,
      theme: "light-border",
      placement: "right",
      popperOptions: {
        modifiers: [
          {
            name: "flip",
            options: {
              fallbackPlacements: ["left", "bottom", "top"],
            },
          },
          {
            name: "preventOverflow",
            options: {
              boundary: appendTarget,
              mainAxis: true,
              altAxis: true,
              padding: 8,
            },
          },
        ],
      },
    });
    fireAnnotationShown(anchor, anchor.closest("section"));
  }

  /**
   * Handle PDF export when pdfSeparateFragments is already enabled.
   * Reveal.js has cloned pages per fragment step. Show the correct
   * annotation tooltip on each page that has a current annotation fragment.
   * @param {NodeList} slides
   */
  function handlePdfWithSeparateFragments(slides) {
    for (const slide of slides) {
      if (!slide.dataset.hasAnnotationFragments) continue;

      const current = slide.querySelector(
        `${SEL_ANNOTATION_FRAGMENT}.current-fragment`
      );
      if (current) {
        showPdfAnnotation(
          slide.closest(".pdf-page") || slide,
          current.dataset.targetCell,
          current.dataset.targetAnnotation
        );
      }
    }
  }

  /**
   * Handle PDF export when pdfSeparateFragments is disabled (default).
   * Clones slides for each annotation step so that each annotation
   * appears on its own PDF page without affecting other slides.
   * @param {NodeList} slides
   */
  function handlePdfWithoutSeparateFragments(slides) {
    for (const slide of slides) {
      if (!slide.dataset.hasAnnotationFragments) continue;

      const steps = getAnnotationSteps(slide);
      if (steps.length === 0) continue;

      const pageElement = slide.closest(".pdf-page") || slide;
      const template = pageElement.cloneNode(true);

      // Show annotation 0 on the original page.
      setFragmentState(pageElement, steps[0].index, steps[0].index);
      showPdfAnnotation(
        pageElement,
        steps[0].targetCell,
        steps[0].targetAnnotation
      );

      // Clone for each remaining annotation step.
      let insertAfter = pageElement;
      for (let i = 1; i < steps.length; i++) {
        const clone = template.cloneNode(true);
        setFragmentState(clone, steps[i].index, steps[i].index);
        // findShownAnchor reads the layout, which a detached clone does not have.
        insertAfter.parentNode.insertBefore(clone, insertAfter.nextSibling);
        insertAfter = clone;
        showPdfAnnotation(
          clone,
          steps[i].targetCell,
          steps[i].targetAnnotation
        );
      }
    }
  }

  /**
   * Entry point for PDF export handling.
   * @param {Object} config
   */
  function handlePdfExport(config) {
    // Snapshot into a static array: cloning inserts new section elements
    // which would cause a live NodeList to grow during iteration.
    const slides = [...document.querySelectorAll(".reveal .slides section")];

    if (config.pdfSeparateFragments) {
      handlePdfWithSeparateFragments(slides);
    } else {
      handlePdfWithoutSeparateFragments(slides);
    }
  }

  // --- Plugin entry ---------------------------------------------------------

  return {
    id: "RevealJsCodefrag",

    init: function (deck) {
      const config = deck.getConfig();
      // A deck with `enabled: false` gets nothing from the plugin: no
      // fragment, no tooltip patch and no style.
      if (!getEnabled(config)) return;

      // The stylesheet applies only below this class.
      deck.getRevealElement().classList.add("codefrag");

      patchTooltipOverflow = getPatchTooltipOverflow(config);
      onAnnotationShownName = getOnAnnotationShown(config);

      if (patchTooltipOverflow) deck.on("ready", patchAnnotationTooltips);

      // Phase 1: before Reveal.js sortAll() for correct DOM-order indexing.
      createAnnotationFragments();

      // Phase 2: after sortAll() has assigned final highlight indices.
      deck.on("ready", setupLineHighlightAnnotations);

      deck.on("fragmentshown", onFragmentChanged);
      deck.on("fragmenthidden", onFragmentChanged);
      deck.on("slidechanged", onSlideChanged);

      // PDF export: clone annotated slides so each step gets its own page.
      deck.on("pdf-ready", function () {
        handlePdfExport(deck.getConfig());
      });
    },
  };
};
