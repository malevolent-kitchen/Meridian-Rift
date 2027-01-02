// THIS IS AN APHELION UI FILE
import { expect, it } from 'bun:test';
import {
  lockedMarks,
  paintableRows,
  regionAt,
  regionBounds,
  regionOutline,
} from './regions';

it('reads regions past the ninth, which the rows mark with letters', () => {
  const zones = Array.from({ length: 12 }, (_, index) => `zone ${index + 1}`);
  const rows = ['0ac', '9a0'];
  expect(regionAt(rows, zones, 1, 0)).toBe('zone 10');
  expect(regionAt(rows, zones, 2, 0)).toBe('zone 12');
  expect(regionAt(rows, zones, 0, 1)).toBe('zone 9');
  expect(regionAt(rows, zones, 0, 0)).toBeNull();
  expect(regionAt(rows, zones, 3, 0)).toBeNull();
  expect(regionBounds(rows, zones, 'zone 10')).toEqual([1, 0, 1, 1]);
  expect(regionBounds(rows, zones, 'zone 11')).toBeNull();
  expect(regionOutline(rows, zones, 'zone 12', 4)).toHaveLength(4);
});

it('keeps locked regions and pixels without one out of the draw mask', () => {
  const zones = Array.from({ length: 10 }, (_, index) => `zone ${index + 1}`);
  const rows = ['01a', 'a10'];
  expect(paintableRows(rows, lockedMarks(zones, {}))).toEqual(['011', '110']);
  const locked = lockedMarks(zones, { 'zone 10': 'Covered.' });
  expect(paintableRows(rows, locked)).toEqual(['010', '010']);
  expect(paintableRows(undefined, lockedMarks(zones, null))).toBeUndefined();
});
