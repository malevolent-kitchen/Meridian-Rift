// THIS IS AN APHELION UI FILE

import { useLayoutEffect, useRef, useState } from 'react';
import { Icon } from 'tgui-core/components';
import {
  offerPastedImage,
  withdrawPastedImage,
} from '../../capture/controller';
import { MAX_SIDE } from '../../capture/dom-snapshot';
import type { PictureActions } from './pictures';
import { ReportButton } from './ReportButton';
import { say } from './strings';
import type { ReportLimits, ReportPicture } from './types';

/** Decode only the image from the paste event. A copied URL or file path is never fetched. */
async function clipboardImage(file: File) {
  const bitmap = await createImageBitmap(file);
  try {
    const scale = Math.min(1, MAX_SIDE / Math.max(bitmap.width, bitmap.height));
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(bitmap.width * scale));
    canvas.height = Math.max(1, Math.round(bitmap.height * scale));
    const context = canvas.getContext('2d');
    if (!context) throw new Error('Cannot draw a screenshot');
    context.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
    return canvas;
  } finally {
    bitmap.close();
  }
}

export function ScreenshotUpload(props: {
  actions: PictureActions;
  pictures: ReportPicture[];
  uploadsLeft: number;
  limits: ReportLimits;
  limitId: string;
  fullId?: string;
  busy: boolean;
}) {
  const { actions, pictures, uploadsLeft, limits, limitId, fullId, busy } =
    props;
  const { uploads, uploadBytes } = limits;
  const maxMB = uploadBytes / (1024 * 1024);
  const [error, setError] = useState('');
  const [reading, setReading] = useState(false);
  const hasFile = pictures.some((picture) => picture.source === 'file');
  const pasting = pictures.some(
    (picture) =>
      picture.source === 'file' &&
      (picture.state === 'waiting' || picture.state === 'uploading'),
  );
  const preparing = reading || actions.working('paste');
  const canAdd = !fullId && uploadsLeft > 0;
  const locked = !canAdd || busy || preparing || actions.working('file');

  // The listener lives for the page, but the form can change while an image decodes.
  const latest = useRef({ actions, locked });
  latest.current = { actions, locked };
  useLayoutEffect(() => {
    let left = false;
    let decoding = false;

    // Let the browser paste, but keep the V key out of the game's key bindings.
    function keepPaste(event: KeyboardEvent) {
      if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'v') {
        event.stopPropagation();
      }
    }

    async function paste(event: ClipboardEvent) {
      if (latest.current.locked || decoding) return;
      const files = event.clipboardData?.files;
      if (files?.length) event.preventDefault();
      if (
        files?.length !== 1 ||
        !/^image\/(png|jpeg|webp)$/.test(files[0].type) ||
        files[0].size > uploadBytes
      ) {
        setError(say('p2.invalid', { maxMB }));
        return;
      }
      setError('');
      decoding = true;
      setReading(true);
      try {
        const canvas = await clipboardImage(files[0]);
        if (left) return;
        const { actions } = latest.current;
        actions.pressed('paste');
        actions.paste(offerPastedImage(canvas));
      } catch {
        setError(say('p2.unreadable'));
      } finally {
        decoding = false;
        setReading(false);
      }
    }

    window.addEventListener('keydown', keepPaste, true);
    document.addEventListener('paste', paste);
    return () => {
      left = true;
      withdrawPastedImage();
      window.removeEventListener('keydown', keepPaste, true);
      document.removeEventListener('paste', paste);
    };
  }, [uploadBytes, maxMB]);

  return (
    <div className="BugReport__card BugReport__upload">
      <div className="BugReport__pictureRow">
        <span className="BugReport__tickLabel">
          <Icon name="clipboard" className="BugReport__tickIcon" />
          {canAdd ? (
            <>
              {say('p2.paste')} <kbd>Ctrl+V</kbd>
            </>
          ) : (
            say('p2.files')
          )}
        </span>
        <ReportButton
          icon="folder-open"
          aria-disabled={locked || undefined}
          aria-describedby={fullId ?? limitId}
          className={locked ? 'BugReport__locked' : undefined}
          onClick={() => {
            if (locked) return;
            setError('');
            actions.take('file');
            actions.pressed('file');
          }}
        >
          {say(hasFile ? 'p2.another' : 'p2.file')}
        </ReportButton>
      </div>
      {canAdd && (
        <div className="BugReport__hint">{say('p2.hint', { maxMB })}</div>
      )}
      <div className="BugReport__limitLine" id={limitId} aria-live="polite">
        <Icon name="clock" />
        {uploadsLeft > 0
          ? say('p2.uploads', { n: uploadsLeft, max: uploads })
          : say('st.limit.pictures', { uploads })}
      </div>
      {uploadsLeft > 0 && (
        <div className="BugReport__hint">{say('p2.cost')}</div>
      )}
      {preparing && !pasting && (
        <span className="BugReport__hint">{say('p2.preparing')}</span>
      )}
      {canAdd && error && (
        <span className="BugReport__error" role="alert">
          {error}
        </span>
      )}
    </div>
  );
}
