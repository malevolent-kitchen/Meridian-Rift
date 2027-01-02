// THIS IS AN APHELION UI FILE
import { useEffect, useState } from 'react';

/** How long a key waits for its second press. */
const PATIENCE = 1000;

/** For what can't be taken back: the first press asks, and a second one on the same target soon after does it. */
export function useConfirm(target: string, action: () => void) {
  const [asked, setAsked] = useState('');
  const asking = asked === target;

  useEffect(() => {
    if (asked) {
      const timer = setTimeout(() => setAsked(''), PATIENCE);
      return () => clearTimeout(timer);
    }
  }, [asked]);

  function press() {
    if (asking) {
      action();
    }
    setAsked(asking ? '' : target);
  }

  return [asking, press] as const;
}
