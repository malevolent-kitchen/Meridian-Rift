// THIS IS AN APHELION UI FILE
import {
  type RefObject,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';

import { WHEEL_STEP, wheelPixels } from '../CharacterPreview/gestures';

/** How long, in milliseconds, the wheel rests before what it's at is picked. */
const WHEEL_REST = 300;

/**
 * The wheel over a box goes through the choices, and round again at the ends.
 * Gives the one it's at, or else what's picked. It's picked once the wheel rests
 * or the pointer leaves: every one on the way would be too many for the server,
 * and its answers would pull the wheel back.
 */
export function useWheelChoice<T>(
  box: RefObject<HTMLElement | null> | undefined,
  choices: T[],
  picked: T,
  pick: (choice: T) => void,
) {
  const [passing, setPassing] = useState<T | null>(null);
  const latest = useRef({ choices, picked, pick });
  useLayoutEffect(() => {
    latest.current = { choices, picked, pick };
  });

  // The element's own listener, as React's can't keep the page from scrolling.
  useEffect(() => {
    const element = box?.current;
    if (!element) {
      return;
    }
    let at: T | null = null;
    let travel = 0;
    let rest: ReturnType<typeof setTimeout> | undefined;

    const settle = () => {
      clearTimeout(rest);
      if (at !== null) {
        latest.current.pick(at);
        at = null;
        setPassing(null);
      }
    };
    const onWheel = (event: WheelEvent) => {
      event.preventDefault();
      travel += wheelPixels(event);
      // A notch is one choice, however far the mouse says it goes.
      if (Math.abs(travel) >= WHEEL_STEP / 2) {
        const now = latest.current;
        const next = now.choices.indexOf(at ?? now.picked) + Math.sign(travel);
        at = now.choices.at(next % now.choices.length) ?? null;
        travel = 0;
        setPassing(at);
        clearTimeout(rest);
        rest = setTimeout(settle, WHEEL_REST);
      }
    };

    element.addEventListener('wheel', onWheel, { passive: false });
    element.addEventListener('pointerleave', settle);
    return () => {
      element.removeEventListener('wheel', onWheel);
      element.removeEventListener('pointerleave', settle);
      settle();
    };
  }, [box]);

  return passing ?? picked;
}
