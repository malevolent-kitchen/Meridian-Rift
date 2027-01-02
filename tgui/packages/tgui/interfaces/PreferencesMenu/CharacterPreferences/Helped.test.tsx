// THIS IS AN APHELION UI FILE
import { expect, it } from 'bun:test';
import { fireEvent, render } from '@testing-library/react';
import { useState } from 'react';

import { Helped, HelpTip } from './Helped';

/** A part of the page that takes its name away by itself, without the rest being drawn again. */
function Drawer() {
  const [open, setOpen] = useState(true);
  return (
    <>
      <button type="button" onClick={() => setOpen(false)}>
        Close
      </button>
      {open && <Helped help="What it does">Name</Helped>}
    </>
  );
}

it('takes the help away together with its name', () => {
  const { getByText, queryByText, unmount } = render(
    <>
      <Drawer />
      <HelpTip />
    </>,
  );
  fireEvent.mouseEnter(getByText('Name'));
  expect(queryByText('What it does')).toBeTruthy();
  fireEvent.click(getByText('Close'));
  expect(queryByText('What it does')).toBeNull();
  unmount();
});
