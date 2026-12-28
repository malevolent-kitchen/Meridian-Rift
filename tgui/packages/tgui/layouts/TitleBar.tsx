//import { useSetAtom } from 'jotai'; // @mod REMOVAL - MERIDIAN_UI
import type { PropsWithChildren } from 'react';
import { Icon } from 'tgui-core/components'; // @mod WAS - MERIDIAN_UI: import { Button, Icon } from 'tgui-core/components';
import { UI_DISABLED, UI_INTERACTIVE, UI_UPDATE } from 'tgui-core/constants';
import { type BooleanLike, classes } from 'tgui-core/react';
import { toTitleCase } from 'tgui-core/string';
/* // @mod REMOVAL START - MERIDIAN_UI
import { kitchenSinkAtom } from '../events/store';
*/ // @mod REMOVAL END
// @mod ADDITION START - MERIDIAN_UI
import { MeridianTitleBarUtilities } from './MeridianTitleBarUtilities';

// @mod ADDITION END

type TitleBarProps = Partial<{
  className: string;
  title: string;
  status: number;
  canClose: BooleanLike;
  onClose: (e) => void;
  onDragStart: (e) => void;
}> &
  PropsWithChildren;

function statusToColor(status: number): string {
  switch (status) {
    case UI_INTERACTIVE:
      return 'good';
    case UI_UPDATE:
      return 'average';
    default:
      return 'bad';
  }
}

export function TitleBar(props: TitleBarProps) {
  const { className, title, status, canClose, onDragStart, onClose, children } =
    props;

  /* // @mod REMOVAL START - MERIDIAN_UI
  const setKitchenSink = useSetAtom(kitchenSinkAtom);
  */ // @mod REMOVAL END

  const finalTitle =
    (typeof title === 'string' &&
      title === title.toLowerCase() &&
      toTitleCase(title)) ||
    title;

  return (
    <div className={classes(['TitleBar', className])}>
      <div
        className="TitleBar__dragZone"
        onMouseDown={(e) => onDragStart?.(e)}
      />
      {status === undefined ? (
        <Icon className="TitleBar__statusIcon" name="tools" opacity={0.5} />
      ) : (
        <Icon
          className="TitleBar__statusIcon"
          color={statusToColor(status)}
          name={status === UI_DISABLED ? 'eye-slash' : 'eye'}
        />
      )}
      <div className="TitleBar__title">{finalTitle}</div>
      {!!children && <div className="TitleBar__buttons">{children}</div>}
      {/* // @mod REMOVAL START - MERIDIAN_UI
      {process.env.NODE_ENV !== 'production' && (
        <Button
          className="TitleBar__buttons TitleBar__KitchenSink"
          icon="bug"
          onClick={() => setKitchenSink((prev) => !prev)}
        />
      )}
      // @mod REMOVAL END */}
      {/* @mod ADDITION START - MERIDIAN_UI */}
      <MeridianTitleBarUtilities />
      {/* @mod ADDITION END */}
      {!!canClose && (
        /* // @mod REMOVAL START - MERIDIAN_UI
        <div className="TitleBar__close" onClick={onClose}>
          <Icon className="TitleBar__close--icon" name="times" />
        </div>
        */ // @mod REMOVAL END
        /* @mod ADDITION START - MERIDIAN_UI */
        <button
          aria-label="Close window"
          className="TitleBar__close"
          onClick={onClose}
          type="button"
        >
          <Icon
            aria-hidden="true"
            className="TitleBar__close--icon"
            name="times"
          />
        </button>
        /* @mod ADDITION END */
      )}
    </div>
  );
}
