// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, jest } from 'bun:test';
import { act, fireEvent, render } from '@testing-library/react';
import { Provider } from 'jotai';
import { loadedMappings } from './assets';
import { handleLoadAssets } from './events/handlers/assets';
import { store } from './events/store';
import { iconMapStateAtom } from './iconMap';
import { IconResourceNotice } from './layouts/IconResourceNotice';

const url = 'https://cdn.test/asset.abc.png';
const assets = {
  'spritesheet_design.css': 'https://cdn.test/asset.123.css',
  'design_32x32.png': url,
  'design_64x32.png': 'https://cdn.test/unused.png',
};
const style = document.createElement('style');
const OriginalImage = globalThis.Image;
const OriginalObserver = globalThis.PerformanceObserver;
let report: (source: string) => void;
let images: HTMLImageElement[];
let cached: boolean;

beforeEach(() => {
  jest.useFakeTimers();
  store.set(iconMapStateAtom, { status: 'idle' });
  style.textContent = `
    .design32x32 { background-image: url("${url}"); }
    .design64x32 { background-image: url("${assets['design_64x32.png']}"); }
  `;
  document.head.append(style);
  Object.defineProperty(style.sheet, 'href', {
    value: assets['spritesheet_design.css'],
    configurable: true,
  });
  // Happy DOM doesn't fetch CSS backgrounds or report resource timings.
  images = [];
  cached = false;
  globalThis.Image = class extends OriginalImage {
    set src(source: string) {
      this.dataset.source = source;
      images.push(this);
    }
    get src() {
      return this.dataset.source!;
    }
    get complete() {
      return cached;
    }
    get naturalWidth() {
      return cached ? 32 : 0;
    }
  };
  report = () => {};
  globalThis.PerformanceObserver = class extends OriginalObserver {
    constructor(callback: PerformanceObserverCallback) {
      super(callback);
      report = (name) => {
        const entry = {
          name,
          initiatorType: 'css',
        } as PerformanceResourceTiming;
        callback(
          {
            getEntries: () => [entry],
            getEntriesByName: (url) => (url === name ? [entry] : []),
            getEntriesByType: (type) => (type === 'resource' ? [entry] : []),
          },
          this,
        );
      };
    }
    observe() {}
  };
});

afterEach(() => {
  for (const name of Object.keys(assets)) delete loadedMappings[name];
  style.remove();
  globalThis.Image = OriginalImage;
  globalThis.PerformanceObserver = OriginalObserver;
  jest.useRealTimers();
});

function openWindow() {
  handleLoadAssets(assets);
  return render(
    <Provider store={store}>
      <IconResourceNotice>
        <input className="design32x32" defaultValue="APC" />
      </IconResourceNotice>
    </Provider>,
  );
}

it('repaints the failed background once and leaves unused sizes alone', () => {
  const view = openWindow();
  const rule = style.sheet!.cssRules[0] as CSSStyleRule;
  const original = rule.style.backgroundImage;
  report('https://cdn.test/unrelated.png');
  report(assets['design_64x32.png']);
  report(url);
  handleLoadAssets(assets);
  report(url);
  jest.advanceTimersByTime(1000);
  expect(images.map((image) => image.src)).toEqual([url]);
  images[0].dispatchEvent(new Event('load'));
  expect(rule.style.backgroundImage).not.toBe(original);
  expect(rule.style.backgroundImage).toContain(url);
  expect(view.queryByText('Retry icons')).toBeNull();
});

it('finishes repairing a sheet while all its icons are filtered out', () => {
  const input = openWindow().getByDisplayValue('APC');
  const rule = style.sheet!.cssRules[0] as CSSStyleRule;
  report(url);
  jest.advanceTimersByTime(1000);
  input.className = '';
  images[0].dispatchEvent(new Event('error'));
  jest.advanceTimersByTime(3000);
  expect(images).toHaveLength(2);
  images[1].dispatchEvent(new Event('load'));
  input.className = 'design32x32';
  expect(rule.style.backgroundImage).toContain(images[1].src);
});

it('repairs every rule sharing an image with a single request', () => {
  const view = openWindow();
  const [first, second] = Array.from(style.sheet!.cssRules) as CSSStyleRule[];
  const original = first.style.backgroundImage;
  second.style.backgroundImage = original;
  handleLoadAssets({ 'design_64x32.png': url });
  view.getByDisplayValue('APC').classList.add('design64x32');
  report(url);
  jest.advanceTimersByTime(1000);
  expect(images).toHaveLength(1);
  images[0].dispatchEvent(new Event('load'));
  expect(first.style.backgroundImage).not.toBe(original);
  expect(second.style.backgroundImage).toBe(first.style.backgroundImage);
});

it('offers a bounded manual retry for a broken sheet with a healthy icon map', () => {
  const view = openWindow();
  const input = view.getByDisplayValue('APC');
  report(url);
  jest.advanceTimersByTime(1000);
  expect(images).toHaveLength(1);
  images[0].dispatchEvent(new Event('error'));
  jest.advanceTimersByTime(3000);
  expect(images[1].src).not.toBe(url);
  act(() => {
    images[1].dispatchEvent(new Event('error'));
    jest.advanceTimersByTime(30000);
  });
  expect(images).toHaveLength(2);
  fireEvent.click(view.getByText('Retry icons'));
  expect(images).toHaveLength(3);
  expect(images[2].src).not.toBe(images[1].src);
  act(() => images[2].dispatchEvent(new Event('load')));
  expect(view.queryByText('Retry icons')).toBeNull();
  expect(view.getByDisplayValue('APC')).toBe(input);
});

it('drops a pending retry when the pooled window closes', () => {
  const view = openWindow();
  report(url);
  view.unmount();
  jest.advanceTimersByTime(30000);
  expect(images).toHaveLength(0);
});

it('ignores a buffered failure for a background already repaired in this window', () => {
  const first = openWindow();
  report(url);
  jest.advanceTimersByTime(1000);
  images[0].dispatchEvent(new Event('error'));
  jest.advanceTimersByTime(3000);
  images[1].dispatchEvent(new Event('load'));
  first.unmount();
  openWindow();
  report(url);
  jest.advanceTimersByTime(1000);
  expect(images).toHaveLength(2);
});

it('does not retry or repaint a healthy cached background', () => {
  const view = openWindow();
  cached = true;
  const rule = style.sheet!.cssRules[0] as CSSStyleRule;
  const original = rule.style.backgroundImage;
  report(url);
  jest.advanceTimersByTime(30000);
  expect(images).toHaveLength(1);
  images[0].dispatchEvent(new Event('load'));
  expect(rule.style.backgroundImage).toBe(original);
  expect(view.queryByText('Retry icons')).toBeNull();
});

it('ignores a different origin with the same local asset filename', () => {
  openWindow();
  loadedMappings['design_32x32.png'] = 'asset.abc.png';
  const base = document.createElement('base');
  base.href = 'https://game.test/';
  document.head.append(base);
  try {
    report(url);
    jest.advanceTimersByTime(1000);
    expect(images).toHaveLength(0);
  } finally {
    base.remove();
  }
});

it('resolves a relative image against the stylesheet on the CDN', () => {
  openWindow();
  const rule = style.sheet!.cssRules[0] as CSSStyleRule;
  rule.style.backgroundImage = 'url("asset.abc.png")';
  report(url);
  jest.advanceTimersByTime(1000);
  expect(images.map((image) => image.src)).toEqual([url]);
});

it('skips a scheduled retry after the mapping changes', () => {
  openWindow();
  report(url);
  jest.advanceTimersByTime(1000);
  images[0].dispatchEvent(new Event('error'));
  handleLoadAssets({ 'design_32x32.png': 'https://cdn.test/new.png' });
  jest.advanceTimersByTime(3000);
  expect(images).toHaveLength(1);
});

it('skips a manual retry after the mapping changes', () => {
  const view = openWindow();
  report(url);
  act(() => jest.advanceTimersByTime(24000));
  handleLoadAssets({ 'design_32x32.png': 'https://cdn.test/new.png' });
  fireEvent.click(view.getByText('Retry icons'));
  expect(images).toHaveLength(2);
  expect(view.queryByText('Retry icons')).toBeNull();
});

it('does not apply a late load to a replaced mapping', () => {
  openWindow();
  const rule = style.sheet!.cssRules[0] as CSSStyleRule;
  const original = rule.style.backgroundImage;
  report(url);
  jest.advanceTimersByTime(1000);
  handleLoadAssets({ 'design_32x32.png': 'https://cdn.test/new.png' });
  images[0].dispatchEvent(new Event('load'));
  expect(rule.style.backgroundImage).toBe(original);
});

it('gives up on stalled image retries and ignores their late events', () => {
  const view = openWindow();
  const rule = style.sheet!.cssRules[0] as CSSStyleRule;
  const original = rule.style.backgroundImage;
  report(url);
  act(() => jest.advanceTimersByTime(24000));
  expect(images).toHaveLength(2);
  images[0].dispatchEvent(new Event('load'));
  images[1].dispatchEvent(new Event('load'));
  expect(rule.style.backgroundImage).toBe(original);
  expect(view.getByText('Retry icons')).toBeDefined();
});
