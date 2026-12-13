// THIS IS AN APHELION UI FILE
import { useEffect, useState } from 'react';
import { loadedMappings } from './assets';

// Both DM spritesheet generators put the size rules before the individual cells.
// For example, design_32x32.png belongs to .design32x32 in spritesheet_design.css.
function spriteRules(url: string) {
  const rules: CSSStyleRule[] = [];
  for (const name in loadedMappings) {
    const file = loadedMappings[name];
    if (!url.endsWith(file)) continue;
    const match = /^(.+)_(\d+x\d+)\.png$/.exec(name);
    if (!match || new URL(file, document.baseURI).href !== url) continue;
    const [, sheet, size] = match;
    const css = loadedMappings[`spritesheet_${sheet}.css`];
    if (!css) continue;
    const href = new URL(css, document.baseURI).href;
    const style = Array.from(document.styleSheets).find((s) => s.href === href);
    if (!style) continue;
    for (const rule of style.cssRules) {
      if (
        !(rule instanceof CSSStyleRule) ||
        rule.selectorText !== `.${sheet}${size}`
      ) {
        continue;
      }
      // A pooled window may replay timings from before the sheet was repaired.
      const src = /^url\(["']?(.*?)["']?\)$/.exec(
        rule.style.backgroundImage,
      )?.[1];
      if (src && new URL(src, href).href === url) rules.push(rule);
      break;
    }
  }
  return rules;
}

type Retry = () => void;

function checkSprite(url: string, report: (retry: Retry) => void) {
  let image: HTMLImageElement | undefined;
  let timer = setTimeout(() => load(false), 1_000);
  const retry = () => load(true);

  function stop() {
    clearTimeout(timer);
    if (image) {
      image.onload = image.onerror = null;
      // Keep a completed image available for the CSS repaint.
      if (!image.complete) image.removeAttribute('src');
      image = undefined;
    }
  }

  function load(skipCache: boolean) {
    if (!spriteRules(url).length) return;
    const src = new URL(url);
    if (skipCache) src.searchParams.set('tgui_retry', String(Date.now()));
    const probe = new Image();
    probe.src = src.href;
    // A healthy CSS image is already in Chromium's image cache.
    if (!skipCache && probe.complete && probe.naturalWidth) return;
    image = probe;

    function failed() {
      stop();
      if (!spriteRules(url).length) return;
      if (skipCache) report(retry);
      else timer = setTimeout(retry, 3_000);
    }

    probe.onload = () => {
      // Chromium keeps the failed background even after the image loads.
      // A fragment repaints it without changing the HTTP request.
      for (const rule of spriteRules(url)) {
        rule.style.backgroundImage = `url("${src.href}#sprite")`;
      }
      stop();
    };
    probe.onerror = failed;
    timer = setTimeout(failed, 10_000);
  }
  return stop;
}

// A stylesheet can load successfully even when its background image failed.
// Resource timing tells us which sizes the browser actually used, including
// cross-origin images whose HTTP status is hidden from the page.
export function useSpriteSheetRetry() {
  const [retry, setRetry] = useState<Retry>();
  useEffect(() => {
    const watching = new Map<string, () => void>();
    const failed = new Set<Retry>();

    function retryFailed() {
      setRetry(undefined);
      for (const load of failed) load();
      failed.clear();
    }

    function report(load: Retry) {
      failed.add(load);
      setRetry(() => retryFailed);
    }

    const observer = new PerformanceObserver((entries) => {
      for (const entry of entries.getEntries() as PerformanceResourceTiming[]) {
        const url = entry.name;
        if (
          entry.initiatorType !== 'css' ||
          !url.includes('.png') ||
          watching.has(url)
        ) {
          continue;
        }
        // Only check usage here. A search can hide every icon mid-retry.
        const rules = spriteRules(url);
        if (rules.some((rule) => document.querySelector(rule.selectorText))) {
          watching.set(url, checkSprite(url, report));
        }
      }
    });
    observer.observe({ type: 'resource', buffered: true });
    return () => {
      observer.disconnect();
      for (const stop of watching.values()) stop();
    };
  }, []);
  return retry;
}
