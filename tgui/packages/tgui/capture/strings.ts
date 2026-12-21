// THIS IS AN APHELION UI FILE

/**
 * Every word the capture overlay shows, keyed by its row in the design's strings sheet. A failed drawing's line is
 * the one the report window gets for the same reason (bug_reporting_capture.dm cancel_ui_capture)
 */
export const STRINGS = {
  'ov.title': 'Capture for your bug report',
  'ov.pasteTitle': 'Pasted screenshot',
  'ov.pasteText':
    'Drag to crop or add the whole image. Sending it uses one upload. Pictures go on GitHub unless you mark them private.',
  'ov.text':
    'Drag to crop or add the whole window. Pictures go on GitHub unless you mark them private.',
  'ov.add': 'Add to report',
  'ov.clear': 'Clear crop',
  'ov.cancel': 'Cancel',
  'ov.close': 'Close',
  'ov.keys': 'Enter adds it · Esc cancels',
  'ov.preparing': 'Getting it ready…',
  'ov.sending': 'Sending… {n}%',
  'ov.sent': 'Added. Go back to the report window to see it.',
  'ov.stopped': 'Sending stopped. Try again.',
  'ov.pasteFailed':
    'Couldn’t prepare this screenshot. Try a smaller crop or choose a file.',
  'ov.tooBigCrop':
    'The image is too large to send. Crop it smaller or use Choose file.',
  'cap.too_big':
    "That window's too big to capture. Add your own screenshot instead.",
  'cap.empty': 'That window has nothing on screen to capture.',
  'cap.failed':
    "That window couldn't be captured. Add your own screenshot instead.",
  'cap.timed_out':
    'The capture took too long. Try again, or add your own screenshot.',
} as const;

export type StringId = keyof typeof STRINGS;

/** Returns a string with its {placeholders} filled in */
export function say(id: StringId, values?: Record<string, number>): string {
  const template: string = STRINGS[id];
  if (!values) return template;
  return template.replace(/\{(\w+)\}/g, (whole, key: string) =>
    key in values ? String(values[key]) : whole,
  );
}
