// THIS IS AN APHELION UI FILE
import {
  autoUpdate,
  FloatingPortal,
  flip,
  offset,
  shift,
  useFloating,
  useTransitionStatus,
} from '@floating-ui/react';
import { useAtom } from 'jotai';
import { type ReactNode, useEffect, useRef, useState } from 'react';
import transparency_checkerboard from 'tgui/assets/transparency_checkerboard.svg';
import { useBackend } from 'tgui/backend';
import { Button, Section, Stack, Tooltip } from 'tgui-core/components';
import { KEY_DELETE } from 'tgui-core/keycodes';
import { classes } from 'tgui-core/react';
import { currentColorAtom } from '../SpriteEditor/atoms';
import {
  colorsAreEqual,
  colorToCssString,
  hsv2rgb,
  isRgb,
  parseHexColorString,
} from '../SpriteEditor/colorSpaces';
import { isTextEntryTarget } from '../SpriteEditor/helpers';
import type { EditorColor, RGBA } from '../SpriteEditor/Types/types';

/** Multiply displayed RGB channels without changing the stored shade or alpha. */
const tintColor = (color: EditorColor, tint: EditorColor): RGBA => {
  const source = isRgb(color) ? color : hsv2rgb(color);
  const multiplier = isRgb(tint) ? tint : hsv2rgb(tint);
  return {
    r: Math.round((source.r * multiplier.r) / 255),
    g: Math.round((source.g * multiplier.g) / 255),
    b: Math.round((source.b * multiplier.b) / 255),
    a: source.a,
  };
};

const PaletteContextMenu = ({
  anchor,
  children,
}: {
  anchor: HTMLElement;
  children: ReactNode;
}) => {
  const { refs, floatingStyles, context, placement } = useFloating({
    elements: { reference: anchor },
    open: true,
    placement: 'bottom-start',
    transform: false,
    middleware: [offset(6), flip({ padding: 6 }), shift()],
    whileElementsMounted: (reference, floating, update) =>
      autoUpdate(reference, floating, update, {
        ancestorResize: false,
        ancestorScroll: false,
        elementResize: false,
      }),
  });
  const { isMounted, status } = useTransitionStatus(context, { duration: 200 });
  return (
    isMounted && (
      <FloatingPortal id="tgui-root">
        <div
          ref={refs.setFloating}
          className="Floating Floating--animated Tooltip"
          data-position={placement}
          data-transition={status}
          style={{ ...floatingStyles, pointerEvents: 'auto' }}
        >
          {children}
        </div>
      </FloatingPortal>
    )
  );
};

type CustomPaletteSectionProps = {
  colors: EditorColor[];
  selectedColor: EditorColor;
  onClickColor: (index: number) => void;
  /** Omitted for a read-only section. */
  onClickAddColor?: () => void;
  /** Omitted for a read-only section. */
  onRemoveColor?: (index: number) => void;
  colorContextMenu: (index: number, close: () => void) => ReactNode;
  title?: string;
  /** Shown on the section title, so it can't cover a swatch's menu. */
  titleTooltip?: string;
  canAddColor?: boolean;
  disabledColors?: boolean[];
  footer?: ReactNode;
  /** Each swatch's width and height. */
  swatchSize?: string;
};

const CustomPaletteSection = ({
  colors,
  selectedColor,
  onClickColor,
  onClickAddColor,
  onRemoveColor,
  colorContextMenu,
  title = 'Palette',
  titleTooltip,
  canAddColor,
  disabledColors,
  footer,
  swatchSize = '2em',
}: CustomPaletteSectionProps) => {
  const [contextIndex, setContextIndex] = useState<number>();
  const anchorRef = useRef<HTMLElement>(null);
  const menuRef = useRef<HTMLDivElement>(null);
  useEffect(() => setContextIndex(undefined), [JSON.stringify(colors)]);
  useEffect(() => {
    if (contextIndex === undefined) return;
    const dismissOutside = (event: Event) => {
      if (!menuRef.current?.contains(event.target as Node))
        setContextIndex(undefined);
    };
    const dismissEscape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setContextIndex(undefined);
    };
    document.addEventListener('mousedown', dismissOutside, true);
    document.addEventListener('contextmenu', dismissOutside, true);
    document.addEventListener('keydown', dismissEscape);
    return () => {
      document.removeEventListener('mousedown', dismissOutside, true);
      document.removeEventListener('contextmenu', dismissOutside, true);
      document.removeEventListener('keydown', dismissEscape);
    };
  }, [contextIndex]);
  return (
    <Section
      title={
        titleTooltip ? (
          <Tooltip content={titleTooltip} position="bottom-start">
            <span>{title}</span>
          </Tooltip>
        ) : (
          title
        )
      }
    >
      <Stack
        className="CustomSpriteEditor__colors"
        style={{ flexWrap: 'wrap', gap: '0.5rem' }}
      >
        {colors.map((color, i) => {
          const displayColor = colorToCssString(color);
          const disabled = disabledColors?.[i];
          const button = (
            <button
              type="button"
              aria-label={`${title} color ${displayColor}`}
              aria-pressed={colorsAreEqual(color, selectedColor)}
              aria-disabled={disabled}
              className={classes([
                'Button Button--empty Button--color--default SpriteEditor__plainSwatch',
                disabled && 'Button--disabled',
              ])}
              onClick={() => !disabled && onClickColor(i)}
              onMouseOver={(ev) => {
                // Unavailable saved colors still support keyboard removal.
                ev.currentTarget.focus();
              }}
              onContextMenu={(ev) => {
                anchorRef.current = ev.currentTarget.parentElement;
                setContextIndex(i);
                ev.preventDefault();
              }}
              style={{
                fontSize: 'inherit',
                width: swatchSize,
                height: swatchSize,
                backgroundImage: `linear-gradient(${displayColor}, ${displayColor}), url(${transparency_checkerboard})`,
              }}
            />
          );
          return (
            <Stack.Item
              key={i}
              m={0}
              onKeyDown={(ev) => {
                if (onRemoveColor && ev.keyCode === KEY_DELETE) {
                  onRemoveColor(i);
                  setContextIndex(undefined);
                  ev.preventDefault();
                }
              }}
            >
              <span style={{ display: 'inline-flex' }}>{button}</span>
              {contextIndex === i && anchorRef.current && (
                <PaletteContextMenu anchor={anchorRef.current}>
                  <div ref={menuRef}>
                    {colorContextMenu(i, () => setContextIndex(undefined))}
                  </div>
                </PaletteContextMenu>
              )}
            </Stack.Item>
          );
        })}
        {!!onClickAddColor && canAddColor && (
          <Stack.Item m={0}>
            <Button
              inline
              icon="plus"
              aria-label="Add custom color"
              width="2em"
              height="2em"
              onClick={onClickAddColor}
            />
          </Stack.Item>
        )}
      </Stack>
      {footer}
    </Section>
  );
};

export const CustomSpritePalette = ({
  blending,
  serverPalette,
  customPalette,
  availableColors,
  maxCustomColors,
  displayTint,
  defaultPalette,
}: {
  serverPalette: string[];
  customPalette: string[];
  availableColors: string[];
  maxCustomColors: number;
  displayTint: string | null;
  blending?: ReactNode;
  /** Colours offered first, before the drawing has its own. */
  defaultPalette?: string[];
}) => {
  const { act } = useBackend();
  const [currentColor, setCurrentColor] = useAtom(currentColorAtom);
  const colors = serverPalette.map(parseHexColorString);
  const tint = displayTint ? parseHexColorString(displayTint) : undefined;
  const savedColors = customPalette.map((color) => {
    const raw = parseHexColorString(color);
    return tint ? tintColor(raw, tint) : raw;
  });
  const disabledColors = savedColors.map(
    (color) => !availableColors.includes(colorToCssString(color)),
  );
  const swatches = [...colors, ...savedColors];
  const paletteKey = JSON.stringify([
    serverPalette,
    customPalette,
    displayTint,
    disabledColors,
  ]);
  const lastSelection = useRef<
    | {
        index: number;
        previousColor: EditorColor;
        paletteKey: string;
      }
    | undefined
  >(undefined);
  const selectSwatch = (index: number) => {
    // Keep rapid cycles moving while the server acknowledges a saved shade.
    lastSelection.current = { index, previousColor: currentColor, paletteKey };
    if (index < colors.length) {
      setCurrentColor(swatches[index]);
    } else {
      act('selectCustomColor', { color: customPalette[index - colors.length] });
    }
  };
  useEffect(() => {
    const cycle = (step: number) => {
      const previous = lastSelection.current;
      let index =
        previous?.paletteKey === paletteKey &&
        (colorsAreEqual(currentColor, previous.previousColor) ||
          colorsAreEqual(currentColor, swatches[previous.index]))
          ? previous.index
          : swatches.findIndex((color) => colorsAreEqual(color, currentColor));
      if (index === -1) index = step > 0 ? -1 : 0;
      for (let checked = 0; checked < swatches.length; checked++) {
        index = (index + step + swatches.length) % swatches.length;
        if (disabledColors[index - colors.length]) continue;
        selectSwatch(index);
        return true;
      }
      return false;
    };
    const ignoresShortcut = (event: KeyboardEvent | WheelEvent) => {
      return (
        event.defaultPrevented ||
        event.ctrlKey ||
        event.altKey ||
        event.metaKey ||
        event.shiftKey ||
        !!document.querySelector(
          '.Modal, [role="dialog"], [aria-modal="true"]',
        ) ||
        isTextEntryTarget(event.target)
      );
    };
    const keyDown = (event: KeyboardEvent) => {
      if (ignoresShortcut(event) || (event.key !== '[' && event.key !== ']'))
        return;
      if (cycle(event.key === '[' ? -1 : 1)) event.preventDefault();
    };
    const wheel = (event: WheelEvent) => {
      if (ignoresShortcut(event) || !event.deltaY) return;
      const target = event.target;
      if (
        !(target instanceof HTMLElement) ||
        !target.closest(
          '.CustomSpriteEditor__canvas canvas, .CustomSpriteEditor__colors',
        )
      )
        return;
      if (cycle(event.deltaY < 0 ? -1 : 1)) event.preventDefault();
    };
    document.addEventListener('wheel', wheel, { passive: false });
    document.addEventListener('keydown', keyDown);
    return () => {
      document.removeEventListener('wheel', wheel);
      document.removeEventListener('keydown', keyDown);
    };
  });
  // A swatch's menu: save its colour among the account's Custom ones.
  const saveMenu = (color: string, close: () => void) => {
    const unavailable = customPalette.includes(color)
      ? 'This color is already saved.'
      : customPalette.length >= maxCustomColors
        ? 'Remove a custom color to make room.'
        : undefined;
    return (
      <Button
        icon="save"
        disabled={!!unavailable}
        tooltip={unavailable}
        onClick={() => {
          act('savePaletteColor', { color });
          close();
        }}
      >
        Save
      </Button>
    );
  };
  return (
    <Stack vertical>
      {!!defaultPalette && (
        <Stack.Item>
          <CustomPaletteSection
            title="Default"
            colors={defaultPalette.map(parseHexColorString)}
            selectedColor={currentColor}
            swatchSize="1.5em"
            onClickColor={(index) =>
              setCurrentColor(parseHexColorString(defaultPalette[index]))
            }
            colorContextMenu={(index, close) =>
              saveMenu(defaultPalette[index], close)
            }
          />
        </Stack.Item>
      )}
      <Stack.Item>
        <CustomPaletteSection
          titleTooltip="Wheel or [ / ]: previous / next color."
          colors={colors}
          selectedColor={currentColor}
          onClickColor={selectSwatch}
          colorContextMenu={(index, close) =>
            saveMenu(serverPalette[index], close)
          }
        />
      </Stack.Item>
      <Stack.Item>
        <CustomPaletteSection
          title="Custom"
          colors={savedColors}
          selectedColor={currentColor}
          onClickColor={(index) => selectSwatch(colors.length + index)}
          onClickAddColor={() => act('addPaletteColor')}
          onRemoveColor={(index) =>
            act('removePaletteColor', { color: customPalette[index] })
          }
          colorContextMenu={(index, close) => (
            <>
              {(
                [
                  ['Edit', 'pen', 'editPaletteColor'],
                  ['Remove', 'trash', 'removePaletteColor'],
                ] as const
              ).map(([label, icon, action]) => (
                <Button
                  key={action}
                  fluid
                  icon={icon}
                  onClick={() => {
                    act(action, { color: customPalette[index] });
                    close();
                  }}
                >
                  {label}
                </Button>
              ))}
            </>
          )}
          canAddColor={customPalette.length < maxCustomColors}
          disabledColors={disabledColors}
          titleTooltip={
            disabledColors.some(Boolean)
              ? 'Greyed-out colors: this drawing has reached its color limit.'
              : undefined
          }
          footer={blending}
        />
      </Stack.Item>
    </Stack>
  );
};
