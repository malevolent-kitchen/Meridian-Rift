// THIS IS AN APHELION UI FILE
import { useEffect, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

/** How long it says so once it has copied, in ms. */
const SAID_FOR = 1500;

/** Puts a text on the clipboard, and returns whether it's there. */
function copyText(text: string) {
  function fill(event: ClipboardEvent) {
    event.clipboardData?.setData('text/plain', text);
    event.preventDefault();
  }
  document.addEventListener('copy', fill);
  const copied = document.execCommand('copy');
  document.removeEventListener('copy', fill);
  return copied;
}

type Props = {
  text: string;
  title: string;
  /** The text itself or a name for it. */
  label: string;
  /** The colour it copies, to show before the label. */
  swatch?: string;
};

/** Copies a text, and says so for a moment. */
export function CopyButton({ text, title, label, swatch }: Props) {
  // The clicks it's saying so for. Another one starts the time over.
  const [copied, setCopied] = useState(0);
  useEffect(() => {
    if (copied) {
      const timer = setTimeout(() => setCopied(0), SAID_FOR);
      return () => clearTimeout(timer);
    }
  }, [copied]);
  return (
    <button
      type="button"
      className={classes(['Visuals__copy', copied && 'is-done'])}
      title={title}
      onClick={() => copyText(text) && setCopied(copied + 1)}
    >
      {swatch && (
        <span className="Visuals__swatch" style={{ backgroundColor: swatch }} />
      )}
      {copied ? 'COPIED' : label}
      <Icon name={copied ? 'check' : 'copy'} />
    </button>
  );
}
