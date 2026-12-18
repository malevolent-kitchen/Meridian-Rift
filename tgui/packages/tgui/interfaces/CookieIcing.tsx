// THIS IS AN APHELION UI FILE
import { Provider, useAtom } from 'jotai';
import { useBackend } from 'tgui/backend';
import { Window } from 'tgui/layouts';
import { Button, Stack } from 'tgui-core/components';
import {
  type CompactSprite,
  decodeCanvas,
} from './common/CustomSpriteEditor/canvas';
import { artCanvas } from './common/CustomSpriteEditor/GraffitiThumb';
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
  palette: string[];
  sprite: CompactSprite;
};

// A pooled window can still have a different sprite's direction and layer selected.
export const CookieIcing = () => (
  <Window width={450} height={500}>
    <Window.Content>
      <Provider>
        <IcingEditor />
      </Provider>
    </Window.Content>
  </Window>
);

const IcingEditor = () => {
  const { act, data } = useBackend<IcingData>();
  const { cookie, drawMask, palette, sprite, toolFlags, undoStack, redoStack } =
    data;
  const [color, setColor] = useAtom(currentColorAtom);
  const selected = colorToHexString(color).slice(0, 7);
  SpriteEditor.syncBackend(undefined, palette[0]);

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
          data={decodeCanvas(sprite)}
          backgroundImage={artCanvas(cookie)}
          drawMask={drawMask}
          onSampleBackdrop={() => setColor(parseHexColorString(palette[0]))}
        />
      </Stack.Item>
      <Stack.Item>
        <Stack justify="center">
          {palette.map((hex) => (
            <Stack.Item key={hex}>
              <Button
                className="SpriteEditor__plainSwatch"
                aria-label={`Icing ${hex}`}
                aria-pressed={selected === hex}
                width="2em"
                height="2em"
                style={{
                  backgroundImage: `linear-gradient(${hex}, ${hex})`,
                  borderRadius: '50%',
                  outline:
                    selected === hex ? '2px solid currentColor' : undefined,
                  outlineOffset: '1px',
                }}
                onClick={() => setColor(parseHexColorString(hex))}
              />
            </Stack.Item>
          ))}
        </Stack>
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
