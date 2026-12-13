/**
 * Clip - Playback script
 * Starts the clips that ask for autoplay, only when the reader allows motion.
 *
 * @license MIT
 * @copyright 2026 Mickaël Canouil
 * @author Mickaël Canouil
 */
(function () {
  "use strict";

  const reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
  const clips = (root) => Array.from(root.querySelectorAll("video[data-clip-autoplay]"));

  // Without sound, a browser lets a clip start with no action from the reader.
  const play = (video) => {
    if (reduce.matches) return;
    video.muted = true;
    const started = video.play();
    if (started) started.catch(() => {});
  };

  // In a Reveal.js deck, only the clips of the slide on screen start.
  // Reveal.js pauses the clips of a slide when the slide is hidden.
  const start = () => {
    const deck = window.Reveal;
    const slide = deck && deck.getCurrentSlide();
    clips(deck ? slide || document.createElement("div") : document).forEach(play);
  };

  // With embed-resources, the source is a data URI with no media fragment,
  // so the start time comes from data-clip-start.
  const seek = (video) => {
    const begin = Number(video.dataset.clipStart);
    if (!(begin > 0)) return;
    const apply = () => {
      if (video.currentTime === 0) video.currentTime = begin;
    };
    if (video.readyState >= 1) apply();
    else video.addEventListener("loadedmetadata", apply, { once: true });
  };

  const init = () => {
    document.querySelectorAll("video[data-clip-start]").forEach(seek);
    const deck = window.Reveal;
    if (deck) {
      // Reveal.js reads Space on the document as "next slide" and cancels it,
      // so Space on a focused clip would never reach the video controls.
      // With auto-play-media: true, Reveal.js plays every video of the slide,
      // so a play that the reader did not ask for is undone when the clip
      // does not ask for autoplay or the reader asks for reduced motion.
      document.querySelectorAll("video[data-clip]").forEach((video) => {
        let asked = -Infinity;
        const ask = () => (asked = performance.now());
        video.addEventListener("pointerdown", ask);
        video.addEventListener("keydown", (event) => {
          ask();
          if (event.key === " ") event.stopPropagation();
        });
        video.addEventListener("play", () => {
          if (performance.now() - asked < 1000) return;
          if (reduce.matches || !video.hasAttribute("data-clip-autoplay")) video.pause();
        });
      });
      deck.on("ready", start);
      deck.on("slidechanged", start);
      if (deck.isReady()) start();
    } else {
      start();
    }
    reduce.addEventListener("change", () => {
      if (reduce.matches) clips(document).forEach((video) => video.pause());
      else start();
    });
    // On paper, the description and the transcript must be open to be read.
    window.addEventListener("beforeprint", () => {
      document.querySelectorAll("details.clip-details:not([open])").forEach((details) => {
        details.open = true;
        details.dataset.clipPrint = "";
      });
    });
    window.addEventListener("afterprint", () => {
      document.querySelectorAll("details[data-clip-print]").forEach((details) => {
        details.open = false;
        delete details.dataset.clipPrint;
      });
    });
  };

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init);
  else init();
})();
