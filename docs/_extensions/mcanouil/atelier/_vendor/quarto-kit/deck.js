/**
 * Deck script of the Reveal.js format: footer of each PDF page, slide states
 * in scroll view, content that fits its slide, and the names of the controls.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
(() => {
  "use strict";

  // Labels in the language of the document, from the `#kit-labels` JSON element
  // that the glue writes.
  const readLabels = () => {
    const element = document.getElementById("kit-labels");
    if (!element) return {};
    try {
      return JSON.parse(element.textContent) || {};
    } catch (problem) {
      console.error("[kit-labels] the labels are not valid JSON:", problem);
      return {};
    }
  };
  const labels = readLabels();
  const label = (key, fallback) => labels[key] || fallback;

  const statesOf = (element) => (element.dataset.state || "").split(" ").filter(Boolean);

  // A PDF export puts each slide on its own page, but Quarto draws one fixed
  // footer for the whole deck, and Reveal.js draws the slide number of each
  // page outside it. This gives each page a copy of the footer of its slide,
  // or else of the deck, with the slide number of the page at the end of the
  // right slot. A slide with `data-footer="false"` gets no footer. In print,
  // Reveal.js drops `has-dark-background` from some slides, so the `kit-dark`
  // state of the slide also gives the dark colours of the footer.
  // Remove when: never.
  const paginate = () => {
    const deckFooter = document.querySelector(".reveal > .footer.footer-default");
    document.querySelectorAll(".reveal .slides .pdf-page").forEach((page) => {
      const slide = page.querySelector(":scope > section");
      if (!slide || page.querySelector(":scope > .footer") || slide.dataset.footer === "false") return;
      const source = slide.querySelector(".footer") || deckFooter;
      if (!source) return;
      const footer = source.cloneNode(true);
      const dark = statesOf(slide).includes("kit-dark") || slide.classList.contains("has-dark-background");
      footer.classList.toggle("has-dark-background", dark);
      const number = page.querySelector(":scope > .slide-number, :scope > .slide-number-pdf");
      const place = footer.querySelector(".kit-slot-page");
      if (number && place) place.appendChild(number);
      page.appendChild(footer);
    });
  };

  // Reveal.js 5.1.0 to 6.0.2 never puts the `data-state` of the current
  // slide on the viewport in scroll view, so the states of the slide shown
  // before scroll view stay on every slide. This puts the states of the
  // current slide on the viewport. It reads the states of the deck at each
  // change, because a slide can join the deck later.
  // Upstream: https://github.com/hakimel/reveal.js/issues/3965
  // Remove when: the minimum Quarto version bundles a Reveal.js with the fix.
  const watchStates = () => {
    const sync = () => {
      if (!Reveal.isScrollView()) return;
      const slide = Reveal.getCurrentSlide();
      if (!slide) return;
      const all = new Set([...Reveal.getSlidesElement().querySelectorAll("section[data-state]")].flatMap(statesOf));
      const viewport = Reveal.getViewportElement();
      const current = statesOf(slide);
      all.forEach((state) => viewport.classList.toggle(state, current.includes(state)));
    };
    let frame = 0;
    sync();
    Reveal.on("slidechanged", sync);
    window.addEventListener("resize", () => {
      if (frame) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        sync();
      });
    });
  };

  // Smallest text of a table, as a share of its own size.
  const TABLE_MIN = 45;

  // Rounding of the layout at a fraction of a pixel.
  const SLACK = 1;

  // Lowest edge of the content of an element on screen. A box that scrolls ends
  // at its own edge, and an aside at the foot of the slide is not content.
  const contentBottom = (element) => {
    let bottom = -Infinity;
    for (const child of element.children) {
      const rect = child.getBoundingClientRect();
      if ((rect.width === 0 && rect.height === 0) || child.matches("aside, .aside")) continue;
      const { position, overflowY } = getComputedStyle(child);
      if (/absolute|fixed/.test(position)) continue;
      const scrolls = /auto|scroll|hidden/.test(overflowY);
      bottom = Math.max(bottom, rect.bottom, scrolls ? -Infinity : contentBottom(child));
    }
    return bottom;
  };

  // The line that the content of a slide must stay above: the bottom padding of
  // the slide keeps room for the footer, and a small window or a PDF page can
  // put the footer higher than that.
  const floorOf = (slide, scale) => {
    const top = slide.getBoundingClientRect().top;
    const offset = Reveal.isPrintView() ? 0 : parseFloat(slide.style.top) || 0;
    const room = parseFloat(getComputedStyle(slide).paddingBottom);
    const floor = top + (Reveal.getConfig().height - offset - room) * scale;
    const footer = Reveal.isPrintView() ? slide.parentElement.querySelector(":scope > .footer") : document.querySelector(".reveal > .footer");
    const line = footer && footer.getBoundingClientRect();
    return line && line.height > 0 ? Math.min(floor, line.top) : floor;
  };

  const boxOf = (table) => {
    if (table.parentElement.classList.contains("kit-table-scroll")) return table.parentElement;
    const box = document.createElement("div");
    box.className = "kit-table-scroll";
    table.before(box);
    box.append(table);
    return box;
  };

  // While a box scrolls, it is a named group in the Tab order. Reveal.js takes
  // the arrow keys to change the slide, so the box keeps them while it can move.
  // Remove when: never.
  const keepArrows = (event) => {
    const box = event.currentTarget;
    const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
    if (!step || event.target !== box || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
    const left = step > 0 ? box.scrollHeight - box.clientHeight - box.scrollTop : box.scrollTop;
    if (left > SLACK) event.stopPropagation();
  };
  const SCROLL_ATTRIBUTES = ["tabindex", "role", "aria-label"];
  const setScrolling = (box, height, label) => {
    box.style.maxHeight = `${height}px`;
    box.style.overflowY = "auto";
    if (!("kitScroll" in box.dataset)) {
      box.dataset.kitScroll = JSON.stringify(SCROLL_ATTRIBUTES.map((name) => box.getAttribute(name)));
    }
    box.setAttribute("tabindex", "0");
    box.setAttribute("role", "group");
    if (!box.getAttribute("aria-label")) box.setAttribute("aria-label", label);
    box.addEventListener("keydown", keepArrows);
  };
  const clearScrolling = (box) => {
    if (!("kitScroll" in box.dataset)) return;
    JSON.parse(box.dataset.kitScroll).forEach((value, i) => {
      if (value === null) box.removeAttribute(SCROLL_ATTRIBUTES[i]);
      else box.setAttribute(SCROLL_ATTRIBUTES[i], value);
    });
    delete box.dataset.kitScroll;
    box.style.maxHeight = "";
    box.style.overflowY = "";
    box.removeEventListener("keydown", keepArrows);
  };

  // A slide has no scroll bar, so content that is wider or taller than the slide
  // is cut at the edge or runs under the footer. First each table takes smaller
  // text, a step at a time because the cell padding does not scale, until it
  // fits or its text is at the smallest size. A table that is still too wide or
  // too tall keeps the size that fits its width, and scrolls in its own box.
  // Other content that is too tall scrolls in the slide. A slide that is not
  // shown has no layout, so each slide is fitted when it is shown.
  // With reduced motion, `a11y.scss` gives each property a transition of 0.01ms,
  // and a size read during a transition is the old one, so the class
  // `kit-measuring` stops the transitions.
  const measuring = (slide, fit) => {
    slide.classList.add("kit-measuring");
    fit();
    slide.getBoundingClientRect();
    slide.classList.remove("kit-measuring");
  };
  const fitSlide = (slide) => {
    if (!slide || slide.offsetWidth === 0 || slide.classList.contains("stack")) return;
    measuring(slide, () => fitContent(slide));
  };
  const fitContent = (slide) => {
    const print = Reveal.isPrintView();
    if (slide.classList.contains("scrollable") && !print) return;
    clearScrolling(slide);
    slide.style.paddingBottom = "";
    const tables = [...slide.querySelectorAll("table")]
      .filter((table) => table.offsetWidth > 0)
      .map((table) => ({ table, box: boxOf(table), size: 100 }));
    const resize = (entry, size) => {
      entry.size = Math.max(TABLE_MIN, size);
      entry.table.style.fontSize = entry.size === 100 ? "" : `${entry.size}%`;
    };
    tables.forEach((entry) => {
      clearScrolling(entry.box);
      entry.table.classList.remove("kit-table-fitted");
      resize(entry, 100);
      const { table, box } = entry;
      for (let step = 0; step < 8 && table.offsetWidth > box.clientWidth + SLACK && entry.size > TABLE_MIN; step++) {
        resize(entry, (entry.size * box.clientWidth) / table.offsetWidth - 0.5);
      }
      entry.fitted = entry.size;
    });
    const scale = slide.getBoundingClientRect().width / slide.offsetWidth;
    const floor = floorOf(slide, scale);
    const excess = () => (contentBottom(slide) - floor) / scale;
    const tallest = () => Math.max(...tables.map(({ table }) => table.offsetHeight));
    let extra = excess();
    if (extra > SLACK && tables.length > 0) {
      tables.forEach(({ table }) => table.classList.add("kit-table-fitted"));
      extra = excess();
    }
    for (let step = 0; step < 12 && extra > SLACK && tables.some(({ size }) => size > TABLE_MIN); step++) {
      const ratio = Math.max(0.5, 1 - extra / tallest());
      tables.forEach((entry) => resize(entry, entry.size * ratio - 0.5));
      extra = excess();
    }
    if (extra > SLACK) {
      tables.forEach((entry) => {
        entry.table.classList.remove("kit-table-fitted");
        resize(entry, entry.fitted);
      });
    }
    if (print) return;
    tables.forEach(({ table, box }) => {
      const over = (table.getBoundingClientRect().bottom - floor) / scale;
      const room = table.offsetHeight - over;
      const wide = table.offsetWidth > box.clientWidth + SLACK;
      const tall = over > SLACK && room > Reveal.getConfig().height / 4;
      if (tall || wide) setScrolling(box, tall ? room : table.offsetHeight, label("kit-table-scroll", "Scrollable table"));
    });
    if (excess() > SLACK) {
      slide.style.paddingBottom = "0";
      setScrolling(slide, (floor - slide.getBoundingClientRect().top) / scale, label("kit-deck-scroll", "Scrollable slide"));
    }
  };

  // Reveal.js counts the pages of a slide in a PDF export before its tables are
  // fitted, and puts the slide in a box of that height, which cuts the lines
  // that move to the next page. A slide that fits takes one page. A longer one
  // flows over as many pages as it needs, with its footer on the first.
  // Remove when: never.
  const fitPages = () => {
    document.querySelectorAll(".reveal .slides .pdf-page").forEach((page) => {
      const slide = page.querySelector(":scope > section");
      if (!slide) return;
      page.classList.remove("kit-flow");
      fitSlide(slide);
      const height = Reveal.getComputedSlideSize(window.innerWidth, window.innerHeight).height;
      const pageHeight = Math.floor(height * (1 + Reveal.getConfig().margin)) + Reveal.getConfig().pdfPageHeightOffset;
      measuring(slide, () => {
        const flows = contentBottom(slide) - floorOf(slide, 1) > SLACK;
        page.style.setProperty("--kit-page-height", `${pageHeight}px`);
        page.classList.toggle("kit-flow", flows);
        page.style.height = `${pageHeight}px`;
      });
    });
  };

  // Reveal.js and its accessibility plugin name their controls in English only.
  // Upstream: none filed (Reveal.js has no option for these names)
  // Remove when: Reveal.js and quarto-revealjs-a11y take the names from the language of the deck.
  const CONTROL_LABELS = {
    ".revealjs-a11y-skip-link": "kit-deck-skip",
    ".reveal .controls .navigate-left": "kit-deck-previous",
    ".reveal .controls .navigate-right": "kit-deck-next",
    ".reveal .controls .navigate-up": "kit-deck-above",
    ".reveal .controls .navigate-down": "kit-deck-below",
    ".slide-menu": "kit-deck-menu",
  };
  const nameControls = () => {
    Object.entries(CONTROL_LABELS).forEach(([selector, key]) => {
      const name = labels[key];
      if (!name) return;
      document.querySelectorAll(selector).forEach((control) => {
        control.setAttribute("aria-label", name);
        if (control.matches("a") && control.textContent.trim()) control.textContent = name;
      });
    });
  };

  if (!window.Reveal) return;

  // MathJax 2 draws with the STIX fonts of macOS when it finds them. Chromium
  // does not show their script letters, such as `\\mathcal{L}`, so the deck uses
  // the web fonts of MathJax, as on a system without STIX. The maths plugin
  // loads MathJax after this script, which leaves the time to set it up.
  // Upstream: none filed (MathJax 2 has no more releases; Quarto uses it for decks)
  // Remove when: Quarto uses a later MathJax for Reveal.js.
  if (!window.MathJax && /mathjax@2|mathjax\/2/i.test(Reveal.getConfig().math?.mathjax ?? "")) {
    window.MathJax = { "HTML-CSS": { availableFonts: ["TeX"] } };
  }

  // This script loads after Reveal.initialize, so pdf-ready can fire before
  // the listener exists. paginate skips a page that has a footer.
  const printPages = () => {
    paginate();
    fitPages();
  };
  Reveal.on("pdf-ready", printPages);
  if (Reveal.isPrintView()) {
    printPages();
    // Web fonts change the width of a table after the pages are ready.
    document.fonts.addEventListener("loadingdone", fitPages);
    window.addEventListener("beforeprint", fitPages);
  }
  const whenReady = (run) => {
    if (Reveal.isReady()) run();
    else Reveal.on("ready", run);
  };
  const whenLoaded = (run) => {
    if (document.readyState === "complete") run();
    else window.addEventListener("load", run);
  };

  // A slow image or script delays the load event, and the reader can change the
  // slide before it, so the fit starts as soon as Reveal.js is ready.
  whenReady(() => {
    if (Reveal.isPrintView()) return;
    const fitCurrent = () => fitSlide(Reveal.getCurrentSlide());
    Reveal.on("slidechanged", fitCurrent);
    Reveal.on("resize", fitCurrent);
    document.fonts.ready.then(fitCurrent);
    document.fonts.addEventListener("loadingdone", fitCurrent);
    whenLoaded(fitCurrent);
  });
  whenLoaded(() => whenReady(() => {
    watchStates();
    nameControls();
  }));
})();
