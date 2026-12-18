// THIS IS AN APHELION UI FILE
import { Provider, useAtom, useSetAtom } from 'jotai';
import { memo, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Window } from 'tgui/layouts';
import { type HsvaColor, hexToHsva, hsvaToHex } from 'tgui-core/color';
import { Button, Stack } from 'tgui-core/components';
import { Hue, SaturationValue } from './ColorPickerModal/Color';
import { HexColorInput } from './ColorPickerModal/TextSetter';
import {
  type CompactSprite,
  decodeCanvas,
} from './common/CustomSpriteEditor/canvas';
import { artCanvas } from './common/CustomSpriteEditor/GraffitiThumb';
import { artToPixels } from './common/CustomSpriteEditor/graffitiCodec';
import type { GraffitiArt } from './common/CustomSpriteEditor/types';
import { SpriteEditor } from './common/SpriteEditor';
import { currentColorAtom } from './common/SpriteEditor/atoms';
import {
  colorToHexString,
  parseHexColorString,
} from './common/SpriteEditor/colorSpaces';
import type { SpriteEditorData } from './common/SpriteEditor/Types/types';

type IcingData = Pick<
  SpriteEditorData,
  'toolFlags' | 'undoStack' | 'redoStack'
> & {
  cookie: GraffitiArt;
  drawMask: string[];
  sprite: Omit<CompactSprite, 'canvas'>;
  canvas: CompactSprite['canvas'];
};

// A pooled window can still have a different sprite's direction and layer selected.
export const CookieIcing = () => (
  <Window width={450} height={650}>
    <Window.Content>
      <Provider>
        <IcingEditor />
      </Provider>
    </Window.Content>
  </Window>
);

const IcingEditor = () => {
  const { act, data } = useBackend<IcingData>();
  const { cookie, drawMask, sprite, canvas, toolFlags, undoStack, redoStack } =
    data;
  const setColor = useSetAtom(currentColorAtom);

  return (
    <Stack vertical fill>
      <Stack.Item>
        <Stack align="center">
          <Stack.Item grow>
            <SpriteEditor.Toolbar
              toolFlags={toolFlags}
              perButtonProps={(tool) => ({
                inline: true,
                'aria-label': tool.name,
              })}
            />
          </Stack.Item>
          <Stack.Item>
            <SpriteEditor.Undo stack={undoStack} />
            <SpriteEditor.Redo stack={redoStack} />
          </Stack.Item>
        </Stack>
      </Stack.Item>
      <Stack.Item grow minHeight={0} textAlign="center">
        <SpriteEditor.Canvas
          width="100%"
          height="100%"
          data={decodeCanvas({ ...sprite, canvas })}
          backgroundImage={artCanvas(cookie)}
          drawMask={drawMask}
          onSampleBackdrop={(x, y) => {
            const pixel = artToPixels(cookie)[y * cookie.w + x];
            if (pixel) setColor(parseHexColorString(pixel.slice(0, 7)));
          }}
        />
      </Stack.Item>
      <Stack.Item>
        <IcingPalette />
      </Stack.Item>
      <Stack.Item mt={1}>
        <Stack justify="space-between">
          <Stack.Item>
            <Button onClick={() => act('cancel')}>Cancel</Button>
          </Stack.Item>
          <Stack.Item>
            <Button icon="check" color="good" onClick={() => act('finish')}>
              Finish
            </Button>
          </Stack.Item>
        </Stack>
      </Stack.Item>
    </Stack>
  );
};

// The baked and pre-iced sprites in christmas_food.dmi, extended into light-to-dark ramps.
const swatches = [
  '#ffffff #fffaf0 #faf7f1 #f6f6f6 #ebebeb #eaeaea #e7e7e7 #e4e4e4 #dfdfdf #dedede #c7c7c7 #98959e #686571 #4a4a4a #2a2a2a #000000',
  '#f9ebca #f4e2b8 #eed6a4 #e4c48a #d8b478 #cca26a #bf945a #8f4a20 #d88e52 #c97f45 #bd703a #ad6230 #693921 #6b3417 #4a2410 #301b20',
  '#ffe0da #ffaca3 #ff736e #e63946 #d0303a #b01e33 #8a1a22 #581529 #e5402b #e13321 #e0301e #dc2615 #cc3300 #bf2c00 #a62f00 #802b00',
  '#ffedcc #ffceac #ffb970 #e0a060 #ff9933 #e97e08 #c4530a #962e00 #fff9bc #ffff00 #ffeb76 #ffdc55 #f0d068 #e0b844 #c89c2c #91661e',
  '#f2ffbd #cdea6b #8dd742 #3cae28 #339900 #009900 #008000 #336600 #beffcf #78dd85 #3aa04a #29995b #0e910e #058805 #177017 #1e6a2c',
  '#e1fff7 #a2f9dd #53e9bf #25c8ab #129f91 #067978 #125664 #133448 #effaff #bfe2fa #8cc8f0 #51c8e8 #5aa0d8 #3784d4 #3454ad #202f76',
  '#f1e5ff #dfbcff #bd92ff #9665f2 #7467d6 #6744b1 #473080 #2d1a51 #ffe1f4 #ffb7dd #ff86ac #ff5ea4 #e83691 #b9267b #85195a #51133c',
].flatMap((row) => row.split(' '));

// A stroke updates the canvas and history, but doesn't need to redraw the swatches.
const IcingPalette = memo(() => {
  const [color, setColor] = useAtom(currentColorAtom);
  const [custom, setCustom] = useState(false);
  const selected = colorToHexString(color).slice(0, 7);
  // Preserve the chosen hue even at zero saturation. Swatches and the dropper can change the brush too.
  const [mix, setMix] = useState<HsvaColor>();
  const hsva = mix && hsvaToHex(mix) === selected ? mix : hexToHsva(selected);
  const slide = (part: Partial<HsvaColor>) => {
    const next = { ...hsva, ...part };
    setMix(next);
    setColor(parseHexColorString(hsvaToHex(next)));
  };

  return (
    <div className="Graffiti__picker">
      <div className="Graffiti__pickerRow">
        <span className="Graffiti__pickerSwatch">
          <span style={{ backgroundColor: selected }} />
        </span>
        <HexColorInput
          color={selected}
          onChange={(value) => setColor(parseHexColorString(`#${value}`))}
        />
        <Button
          icon={custom ? 'palette' : 'sliders'}
          onClick={() => setCustom(!custom)}
        >
          {custom ? 'Palette' : 'Custom'}
        </Button>
      </div>
      {custom ? (
        <div className="react-colorful">
          <SaturationValue hsva={hsva} onChange={slide} />
          <Hue hue={hsva.h} onChange={slide} />
        </div>
      ) : (
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(16, 1fr)',
            gap: 2,
            height: 140,
          }}
        >
          {swatches.map((hex) => (
            <button
              key={hex}
              type="button"
              className="Button Button--compact Button--empty Button--color--default SpriteEditor__plainSwatch"
              aria-label={`Icing ${hex}`}
              aria-pressed={selected === hex}
              style={{
                backgroundImage: `linear-gradient(${hex}, ${hex})`,
                margin: 0,
                padding: 0,
                height: '100%',
                borderRadius: 2,
                outline:
                  selected === hex ? '2px solid currentColor' : undefined,
              }}
              onClick={() => setColor(parseHexColorString(hex))}
            />
          ))}
        </div>
      )}
    </div>
  );
});
