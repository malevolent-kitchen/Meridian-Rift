// THIS IS AN APHELION UI FILE

import { useEffect, useRef, useState } from 'react';
import { Icon } from 'tgui-core/components';
import {
  type CaptureRequest,
  requestUiSnapshot,
} from '../../capture/controller';
import { MAX_SIDE } from '../../capture/dom-snapshot';
import type { PictureActions } from './pictures';
import { ReportButton } from './ReportButton';
import { say } from './strings';

let pasteId = 0;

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
  hasFile: boolean;
  uploadsLeft: number;
  uploads: number;
  limitId: string;
  fullId?: string;
  busy: boolean;
}) {
  const { actions, hasFile, uploadsLeft, uploads, limitId, fullId, busy } =
    props;
  const [error, setError] = useState('');
  const [reading, setReading] = useState(false);
  const pending = useRef<{ id: number; canvas?: HTMLCanvasElement } | null>(
    null,
  );
  const preparing = reading || actions.working('paste');
  const canAdd = !fullId && uploadsLeft > 0;
  const locked = !canAdd || busy || preparing || actions.working('file');

  // Let the browser paste, but keep the V key out of the game's key bindings.
  useEffect(() => {
    function keepPaste(event: KeyboardEvent) {
      if ((event.ctrlKey || event.metaKey) && event.code === 'KeyV') {
        event.stopPropagation();
      }
    }
    window.addEventListener('keydown', keepPaste, true);
    return () => {
      pending.current = null;
      window.removeEventListener('keydown', keepPaste, true);
    };
  }, []);

  // A late reply must never open the preview for a different paste.
  useEffect(() => {
    return Byond.subscribeTo(
      'bug-report/paste',
      (request: CaptureRequest & { pasteId: number }) => {
        const image = pending.current;
        if (!image?.canvas || image.id !== request.pasteId) {
          Byond.sendMessage('bug-report/capture-cancel', {
            nonce: request.nonce,
          });
          return;
        }
        pending.current = null;
        requestUiSnapshot(request, image.canvas);
      },
    );
  }, []);

  useEffect(() => {
    if (locked) return;
    pending.current = null;
    async function paste(event: ClipboardEvent) {
      const files = event.clipboardData?.files;
      if (pending.current) return;
      if (!files?.length) {
        setError(say('p2.invalid'));
        return;
      }
      event.preventDefault();
      const file = files[0];
      if (
        files.length !== 1 ||
        !/^image\/(png|jpeg|webp)$/.test(file.type) ||
        file.size > 10 * 1024 * 1024
      ) {
        setError(say('p2.invalid'));
        return;
      }
      setError('');
      const id = ++pasteId;
      pending.current = { id };
      setReading(true);
      try {
        const canvas = await clipboardImage(file);
        if (pending.current?.id !== id) return;
        pending.current.canvas = canvas;
        actions.pressed('paste');
        actions.paste(id);
      } catch {
        setError(say('p2.unreadable'));
      } finally {
        setReading(false);
      }
    }
    document.addEventListener('paste', paste);
    return () => document.removeEventListener('paste', paste);
  }, [actions, locked]);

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
      {canAdd && <div className="BugReport__hint">{say('p2.hint')}</div>}
      <div className="BugReport__limitLine" id={limitId} aria-live="polite">
        <Icon name="clock" />
        {uploadsLeft > 0
          ? say('p2.uploads', { n: uploadsLeft, max: uploads })
          : say('st.limit.pictures', { uploads })}
      </div>
      {uploadsLeft > 0 && (
        <div className="BugReport__hint">{say('p2.cost')}</div>
      )}
      {preparing && <span>{say('p2.preparing')}</span>}
      {canAdd && error && <span role="alert">{error}</span>}
    </div>
  );
}
