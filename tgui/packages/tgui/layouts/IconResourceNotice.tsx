// THIS IS AN APHELION UI FILE
import { useAtomValue } from 'jotai';
import type { PropsWithChildren } from 'react';
import { Button, NoticeBox } from 'tgui-core/components';
import { classes } from 'tgui-core/react';
import { iconMapStateAtom, retryIconMap } from '../iconMap';

// Keep the content mounted and give the notice its own space below the title bar.
export function IconResourceNotice(props: PropsWithChildren) {
  const { children } = props;
  const failed = useAtomValue(iconMapStateAtom).status === 'error';
  return (
    <div
      className={classes([
        'IconResourceNotice',
        failed && 'IconResourceNotice--shown',
      ])}
    >
      <div className="IconResourceNotice__status">
        {failed && (
          <NoticeBox className="IconResourceNotice__box">
            <span>Some icons could not load.</span>
            <Button icon="rotate" onClick={retryIconMap}>
              Retry icons
            </Button>
          </NoticeBox>
        )}
      </div>
      <div className="IconResourceNotice__content">{children}</div>
    </div>
  );
}
