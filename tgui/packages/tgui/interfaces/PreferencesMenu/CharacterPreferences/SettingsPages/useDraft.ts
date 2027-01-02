// THIS IS AN APHELION UI FILE
import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { sendAct } from 'tgui/events/act';

import { createSetPreference } from '../../types';

export const save = (id: string, value: unknown) =>
  createSetPreference(sendAct, id)(value);

/** What was just picked, until the server answers. Picking another saves it, or sends it another way. */
export function usePicked<T>(
  id: string,
  value: T,
  slot: number,
  send = (choice: T) => save(id, choice),
) {
  const [picked, setPicked] = useState(value);
  useEffect(() => setPicked(value), [value, slot]);

  function pick(choice: T) {
    setPicked(choice);
    send(choice);
  }

  return [picked, pick, setPicked] as const;
}

/** The last value sent, or what the server has since. Going back to the old one before it answers is a change too. */
export function useLastSent<T>(value: T, slot: number) {
  const sent = useRef(value);
  useEffect(() => {
    sent.current = value;
  }, [value, slot]);
  return sent;
}

type DraftProps = {
  id: string;
  value: string;
  /** What to start from, when it was typed elsewhere and the server may not have it yet. */
  draft?: string;
  slot: number;
  /** The server may refuse it, so what's saved shows again until it answers. */
  mayRefuse?: boolean;
  /** What to save for a text that's only part of the setting. Nothing for one that's wrong. */
  complete?: (text: string) => string | undefined;
};

/** A text being typed. It's saved once its box is left or closed. */
export function useDraft(props: DraftProps) {
  const {
    id,
    value,
    draft = value,
    slot,
    mayRefuse,
    complete = String,
  } = props;
  const [text, setText] = useState(draft);
  const typed = useRef(draft === value ? null : draft);
  const typedIn = useRef(slot);
  const sent = useLastSent(value, slot);

  function type(next: string) {
    typed.current = next;
    setText(next);
  }

  function commit() {
    if (typed.current !== null && typed.current !== sent.current) {
      const whole = complete(typed.current);
      if (whole !== undefined) {
        save(id, whole);
      }
      if (mayRefuse || whole === undefined) {
        setText(value);
      } else {
        sent.current = typed.current;
      }
    }
    typed.current = null;
  }

  function revert() {
    typed.current = null;
    setText(value);
  }

  // An answer to the last save leaves what's typed since alone. Another
  // character's text doesn't: the last one's was saved as its box was left.
  useEffect(() => {
    if (typed.current === null || typedIn.current !== slot) {
      typedIn.current = slot;
      revert();
    }
  }, [value, slot]);

  const lastCommit = useRef(commit);
  useLayoutEffect(() => {
    lastCommit.current = commit;
  });
  useEffect(() => () => lastCommit.current(), []);

  return { text, type, commit, revert };
}
