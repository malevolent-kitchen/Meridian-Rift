// THIS IS AN APHELION UI FILE
import { describe, expect, it, mock } from 'bun:test';
import { fireEvent, render } from '@testing-library/react';

import { ChoicedSelection } from './ChoicedSelection';

const props = {
  name: 'Hair',
  icons: { Bald: 'hair0', Afro: 'hair1' },
  options: ['Bald', 'Afro'],
  selected: 'Bald',
};

describe('shared preference icon picker', () => {
  it('uses the latest action even when the icon grid stays the same', () => {
    const stale = mock(),
      current = mock();
    const view = render(<ChoicedSelection {...props} onSelect={stale} />);
    const afro = view.getByLabelText('Afro');
    view.rerender(<ChoicedSelection {...props} onSelect={current} />);
    fireEvent.click(afro);
    expect(stale).not.toHaveBeenCalled();
    expect(current).toHaveBeenCalledTimes(1);
    expect(current).toHaveBeenCalledWith('Afro');
    view.unmount();
  });

  it("draws its icons from character setup's sheet, or from the one it is given", () => {
    const view = render(<ChoicedSelection {...props} onSelect={() => {}} />);
    const icon = () =>
      view.getByLabelText('Afro').querySelector('.hair1')?.classList;
    expect(icon()?.contains('preferences32x32')).toBe(true);
    view.rerender(
      <ChoicedSelection
        {...props}
        sheet="editor_hair32x32"
        onSelect={() => {}}
      />,
    );
    expect(icon()?.contains('editor_hair32x32')).toBe(true);
    expect(icon()?.contains('preferences32x32')).toBe(false);
    view.unmount();
  });
});
