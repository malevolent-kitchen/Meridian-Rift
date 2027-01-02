// THIS IS AN APHELION UI FILE
import {
  autoUpdate,
  flip,
  hide,
  offset,
  shift,
  useFloating,
} from '@floating-ui/react';
import { useEffect } from 'react';
import { classes } from 'tgui-core/react';

export type TileTarget = { tile: HTMLElement; name: string };

type Props = {
  target: TileTarget | null;
  placement?: 'right' | 'top' | 'bottom-start';
  className?: string;
};

/** One tooltip for a whole grid, at the tile that's hovered or focused. */
export function TileTooltip(props: Props) {
  const { target, placement = 'top', className = 'Floating' } = props;
  // Kept mounted, with no tile at first: useFloating's root context keeps the
  // first reference it's given, so one mounted on a tile would stay on it.
  const { refs, floatingStyles, middlewareData, update } = useFloating({
    elements: { reference: target?.tile ?? null },
    placement,
    middleware: [
      offset(6),
      flip({ padding: 8 }),
      shift({ padding: 8 }),
      hide(),
    ],
    // Placed again as the grid or the window scrolls or resizes, and as the
    // opening animations end, below. A tile never changes size, and the name
    // changes with its tile.
    whileElementsMounted: (reference, floating, update) =>
      autoUpdate(reference, floating, update, {
        elementResize: false,
        layoutShift: false,
      }),
  });
  // A tile moves by itself only while the picker opens: the flyout unfolds
  // and the tiles slide in. Placed again as each of those ends.
  const tile = target?.tile;
  useEffect(() => {
    const flyout = tile?.closest('.fly');
    flyout?.addEventListener('animationend', update);
    return () => flyout?.removeEventListener('animationend', update);
  }, [tile, update]);
  // A tile the search took away, gone before the grid has dropped its name.
  if (!target?.tile.isConnected) {
    return null;
  }
  return (
    <div
      ref={refs.setFloating}
      className={classes(['Tooltip', className])}
      style={{
        ...floatingStyles,
        visibility: middlewareData.hide?.referenceHidden ? 'hidden' : undefined,
      }}
      aria-hidden="true"
    >
      {target.name}
    </div>
  );
}
