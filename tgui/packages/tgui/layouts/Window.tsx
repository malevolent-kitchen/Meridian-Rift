/**
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

import {
  type ComponentProps,
  type PropsWithChildren,
  type ReactNode,
  useEffect,
  useLayoutEffect,
  useState,
} from 'react';
import type { Box } from 'tgui-core/components'; // @mod WAS: import { type Box, KeyListener } from 'tgui-core/components';
import { UI_DISABLED, UI_INTERACTIVE } from 'tgui-core/constants';
import { globalEvents } from 'tgui-core/events';
// import { KEY_ALT } from 'tgui-core/keycodes'; // @mod REMOVAL
import { type BooleanLike, classes } from 'tgui-core/react';
import { decodeHtmlEntities } from 'tgui-core/string';
import { useBackend } from '../backend';
import {
  dragStartHandler,
  recallWindowGeometry,
  resizeStartHandler,
  setWindowKey,
  setWindowPosition,
  storeWindowGeometry,
} from '../drag';
import { suspendStart } from '../events/handlers/suspense';
import { useWindowSizing } from '../hooks/useWindowSizing'; // @mod ADDITION - window sizing
import { createLogger } from '../logging';
import { IconResourceNotice } from './IconResourceNotice'; // @mod ADDITION - ICON_MAP - tg #98320
import { Layout } from './Layout';
import { TitleBar } from './TitleBar';

const logger = createLogger('Window');
const DEFAULT_SIZE: [number, number] = [400, 600];

type Props = Partial<{
  buttons: ReactNode;
  canClose: BooleanLike;
  height: number;
  theme: string;
  title: string;
  width: number;
}> &
  PropsWithChildren;

export function Window(props: Props) {
  const {
    canClose = true,
    theme,
    title,
    children,
    buttons,
    width,
    height,
  } = props;

  const { config, suspended, debug } = useBackend();
  // @mod ADDITION START - window sizing
  const { promptClass, fitBeforeShow } = useWindowSizing(
    config.interface?.name ?? '',
    suspended,
  );
  // @mod ADDITION END

  const [isReadyToRender, setIsReadyToRender] = useState(false);

  // We need to set the window to be invisible before we can set its geometry
  // Otherwise, we get a flicker effect when the window is first rendered
  useLayoutEffect(() => {
    Byond.winset(Byond.windowId, {
      'is-visible': false,
    });
    setIsReadyToRender(true);
  }, []);

  const { scale } = config?.window || false;

  useEffect(() => {
    let cancelled = false;

    if (!suspended && isReadyToRender) {
      const updateGeometry = async () => {
        const options = {
          ...config.window,
          size: DEFAULT_SIZE,
        };

        if (width && height) {
          options.size = [width, height];
        }
        if (config.window?.key) {
          setWindowKey(config.window.key);
        }
        /* // @mod REMOVAL START - window sizing lifecycle
        await recallWindowGeometry(options);
        */ // @mod REMOVAL END
        // @mod ADDITION START - window sizing lifecycle
        await recallWindowGeometry(options, () => cancelled);
        // @mod ADDITION END
        await fitBeforeShow(() => cancelled, options); // @mod ADDITION - window sizing
        if (cancelled) {
          return;
        }
        Byond.winset(Byond.windowId, {
          'is-visible': true,
        });
        Byond.sendMessage('visible');
        globalEvents.emit('window-geometry-finished');

        logger.log('set to visible');
      };

      Byond.winset(Byond.windowId, {
        'can-close': Boolean(canClose),
      });
      logger.log('mounting');
      updateGeometry();
    }
    return () => {
      cancelled = true;
      logger.log('unmounting');
    };
  /* // @mod REMOVAL START - prompt sizing lifecycle
  }, [isReadyToRender, suspended, width, height, scale]);
  */ // @mod REMOVAL END
  // @mod ADDITION START - prompt sizing lifecycle
  }, [isReadyToRender, suspended, width, height, scale, fitBeforeShow]);
  // @mod ADDITION END

  // Determine when to show dimmer
  const showDimmer =
    config.user &&
    (config.user.observer
      ? config.status < UI_DISABLED
      : config.status < UI_INTERACTIVE);

  return suspended ? null : (
    /* // @mod REMOVAL START - prompt sizing
    <Layout className="Window" theme={theme}>
    */ // @mod REMOVAL END
    // @mod ADDITION START - prompt sizing
    <Layout className={classes(['Window', promptClass])} theme={theme}>
      {/* @mod ADDITION END */}
      <TitleBar
        title={title || decodeHtmlEntities(config.title)}
        status={config.status}
        onDragStart={dragStartHandler}
        onClose={suspendStart}
        canClose={canClose}
      >
        {buttons}
      </TitleBar>
      <div
        className={classes([
          'Window__rest',
          debug.debugLayout && 'debug-layout',
        ])}
      >
        {/* // @mod REMOVAL START - ICON_MAP - tg #98320
        {!suspended && children}
        // @mod REMOVAL END */}
        {/* @mod ADDITION START - ICON_MAP - tg #98320 */}
        <IconResourceNotice>{!suspended && children}</IconResourceNotice>
        {/* @mod ADDITION END */}
        {showDimmer && <div className="Window__dimmer" />}
      </div>
      <div
        className="Window__resizeHandle__e"
        onMouseDown={resizeStartHandler(1, 0) as any}
      />
      <div
        className="Window__resizeHandle__s"
        onMouseDown={resizeStartHandler(0, 1) as any}
      />
      <div
        className="Window__resizeHandle__se"
        onMouseDown={resizeStartHandler(1, 1) as any}
      />
    </Layout>
  );
}

type ContentProps = Partial<{
  className: string;
  fitted: boolean;
  scrollable: boolean;
  vertical: boolean;
}> &
  ComponentProps<typeof Box> &
  PropsWithChildren;

function WindowContent(props: ContentProps) {
  const { className, fitted, children, ...rest } = props;
  // const [altDown, setAltDown] = useState(false); // @mod REMOVAL

  function dragStartIfAltHeld(event: React.MouseEvent<HTMLDivElement>): void {
    if (event.altKey && event.button === 0 && !event.defaultPrevented) { // @mod WAS: if (altDown) {
      dragStartHandler(event);
    }
  }

  useLayoutEffect(() => {
    return Byond.subscribeTo('resetposition', () => {
      setWindowPosition([0, 0]);
      storeWindowGeometry();
    });
  }, []);

  return (
    <Layout.Content
      onMouseDown={dragStartIfAltHeld}
      className={classes(['Window__content', className])}
      {...rest}
    >
      {/* // @mod REMOVAL START
      <KeyListener
        onKeyDown={(evt) => {
          if (KEY_ALT === evt.code) {
            setAltDown(true);
          }
        }}
        onKeyUp={(evt) => {
          if (KEY_ALT === evt.code) {
            setAltDown(false);
          }
        }}
      />
      // @mod REMOVAL END */}
      {fitted ? (
        children
      ) : (
        <div className="Window__contentPadding">{children}</div>
      )}
    </Layout.Content>
  );
}

Window.Content = WindowContent;
