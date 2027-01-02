// THIS IS AN APHELION UI FILE
import { sum } from 'es-toolkit';
import { atom, useAtomValue, useSetAtom } from 'jotai';
import { useEffect, useRef, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { classes } from 'tgui-core/react';

import type { FeatureChoicedServerData } from '../../preferences/features/base';
import type { PreferencesMenuData } from '../../types';
import { usePreferencesData } from '../../usePreferencesData';
import { useServerPrefs } from '../../useServerPrefs';
import { choiceName } from './inputs';
import { Portrait } from './Portrait';
import type { RowProps } from './Row';
import { type End, HELLO_WORLD, TURN, TURNS } from './turns';
import { usePicked } from './useDraft';

/** No pick: the bubble the character's organs give them. */
const NATURAL = 'natural';
const PLAIN = 'default';

/** An icon with a bubble is this many pixels wide and high, and the character's tile is its lower left. */
const ICON = 64;
const TILE = 32;
/** How big the picture shows a pixel of the game. */
const SCALE = 5;
/** Where the words go, from the top of the picture. */
const TOP = 16;
/** Where the tile goes. The words start ten of the game's pixels over it. */
const HEAD = TOP + 10 * SCALE;
/** How long one bubble is shown before its other pictures are asked for, in milliseconds. */
const REST = 500;

type BubbleChoices = FeatureChoicedServerData & {
  /** Each icon file, and in it each bubble with the frame times of its four pictures. */
  files: Record<string, Record<string, string>>;
};

type Bubble = {
  icon: string;
  name: string;
  /** The frame times of its pictures, as `delaysOf` reads them. */
  times: string[];
};

/** How long all the turns take together, in tenths of a second. */
const ROUND = TURN * TURNS.length;
/** Each turn shows for its part of the round. */
const TAKING_TURNS: Keyframe[] = [
  { opacity: 1, easing: 'step-end' },
  { opacity: 0, offset: TURN / ROUND },
  { opacity: 0 },
];

/** The bubble under the pointer, which the picture tries on. */
const pointedBubbleAtom = atom<string | null>(null);

/** Finds a bubble's pictures. */
function useBubbles() {
  const data = usePreferencesData();
  const choices = useServerPrefs()?.speech_bubble as BubbleChoices | undefined;
  const files = Object.entries(choices?.files ?? {});

  return (id: string): Bubble | undefined => {
    const name = id === NATURAL ? (data.species_bubble ?? PLAIN) : id;
    const file = files.find(([, bubbles]) => name in bubbles);
    return file && { icon: file[0], name, times: file[1][name].split('|') };
  };
}

/** The character with their words over their head and their bubble beside it, each where the game has it. */
export function SpeechPicture() {
  const { data } = useBackend<PreferencesMenuData>();
  // The bubble grows with the body. The words don't, they only go up.
  const scale = SCALE * (data.character_preview?.transform?.[0] ?? 1);
  return (
    <Portrait scale={scale} top={HEAD}>
      <ShownBubble scale={scale} />
    </Portrait>
  );
}

/** The bubble under the pointer, or else the picked one. */
function ShownBubble({ scale }: { scale: number }) {
  const { data } = useBackend<PreferencesMenuData>();
  const pointed = useAtomValue(pointedBubbleAtom);
  const { ic_chat_color, speech_bubble } =
    data.character_preferences.non_contextual;
  const bubble = useBubbles()(pointed ?? String(speech_bubble));
  return (
    <Turns
      key={bubble?.name}
      bubble={bubble}
      scale={scale}
      colour={String(ic_chat_color)}
    />
  );
}

type TurnsProps = { bubble?: Bubble; scale: number; colour: string };

/** The bubble's four pictures by turns, each with what brings it. The first stands alone until all of them are here. */
function Turns({ bubble, scale, colour }: TurnsProps) {
  const [hasRested, setHasRested] = useState(false);
  const turns = useRef<HTMLDivElement>(null);
  const loaded = useRef(0);
  const repeat = useRepeat();

  useEffect(() => {
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) {
      return;
    }
    const timer = setTimeout(() => setHasRested(true), REST);
    return () => clearTimeout(timer);
  }, []);

  function start(sheet: HTMLImageElement, times: string, turn: number) {
    const delays = delaysOf(times);
    if (delays.length > 1) {
      // The first may stand alone. The others start with their first frame whenever it's their turn.
      const length = turn ? ROUND : sum(delays);
      const frames = framesOf(delays, sheet.naturalWidth / ICON, length);
      repeat(sheet, frames, length, turn);
    }
    loaded.current++;
    if (turns.current && loaded.current === TURNS.length) {
      Array.from(turns.current.children).forEach((element, place) => {
        repeat(element, TAKING_TURNS, ROUND, place);
      });
    }
  }

  return (
    <div ref={turns}>
      {(hasRested ? TURNS : TURNS.slice(0, 1)).map(({ when, end }, turn) => (
        <div key={when} className="SpeechTurn">
          {bubble && (
            <MovingBubble
              file={Byond.iconRefMap[bubble.icon]}
              state={`${bubble.name}${turn}`}
              scale={scale}
              onLoad={(sheet) => start(sheet, bubble.times[turn], turn)}
            />
          )}
          {end && <HelloWorld end={end} colour={colour} />}
          <p>{when}</p>
        </div>
      ))}
    </div>
  );
}

/** Plays endless animations until the component goes. Without their element they'd go on, and keep the window drawing. */
function useRepeat() {
  const playing = useRef<Animation[]>([]);
  useEffect(
    () => () => {
      for (const animation of playing.current) {
        animation.cancel();
      }
    },
    [],
  );

  return (
    element: Element,
    frames: Keyframe[],
    length: number,
    turn: number,
  ) => {
    playing.current.push(
      element.animate(frames, {
        duration: length * 100,
        iterations: Number.POSITIVE_INFINITY,
        iterationStart: 1 - turn / TURNS.length,
      }),
    );
  };
}

function HelloWorld({ end, colour }: { end: End; colour: string }) {
  return (
    <svg
      viewBox="0 0 51 9"
      width={51 * SCALE}
      height={9 * SCALE}
      style={{
        left: `calc(50% - ${(TILE / 2 + end.left) * SCALE}px)`,
        top: TOP,
        color: colour,
      }}
    >
      <path opacity=".5" d={HELLO_WORLD.soft + end.soft} />
      <path d={HELLO_WORLD.solid + end.solid} />
      <path fill="currentColor" d={HELLO_WORLD.letters + end.letters} />
    </svg>
  );
}

type MovingBubbleProps = {
  file?: string;
  state: string;
  scale: number;
  onLoad: (sheet: HTMLImageElement) => void;
};

/** One picture as it moves in the game: all its frames side by side, from the client's own icons, with one in view. */
function MovingBubble({ file, state, scale, onLoad }: MovingBubbleProps) {
  return (
    file && (
      <span
        className="SpeechBubble"
        style={{
          left: `calc(50% - ${(TILE / 2) * scale}px)`,
          top: HEAD - (ICON - TILE) * scale,
          scale,
        }}
      >
        <img
          alt=""
          src={`${file}?state=${state}&sheet`}
          onLoad={(event) => onLoad(event.currentTarget)}
        />
      </span>
    )
  );
}

/** How long each frame stands, in tenths of a second. "3,1x4" is one of 3 and four of 1, and a still has nothing. */
const delaysOf = (times: string) =>
  times.split(',').flatMap((run) => {
    const [delay, count = 1] = run.split('x').map(Number);
    return Array<number>(count).fill(delay);
  });

/** Where the sheet goes for each frame, and when. They start over until the time is full. */
function framesOf(delays: number[], columns: number, length: number) {
  const frames: Keyframe[] = [];
  for (let at = 0; at < length; ) {
    const frame = frames.length % delays.length;
    frames.push({
      offset: at / length,
      translate: `${-(frame % columns) * ICON}px ${-Math.floor(frame / columns) * ICON}px`,
      easing: 'step-end',
    });
    at += delays[frame];
  }
  return frames;
}

/** Every bubble. The picture tries on the one under the pointer. */
export function BubblePicker(props: RowProps) {
  const { row, label, value, limits, slot, lit } = props;
  const [picked, pick] = usePicked(row.id, String(value), slot);
  const setPointed = useSetAtom(pointedBubbleAtom);
  const bubbleOf = useBubbles();

  useEffect(() => () => setPointed(null), []);

  return (
    <div
      className={classes(['SpeechBubbles', lit && 'SettingRow--lit'])}
      role="group"
      aria-label={label}
      data-setting={row.id}
      onMouseLeave={() => setPointed(null)}
      onBlur={() => setPointed(null)}
    >
      {limits?.choices?.map((id) => {
        const bubble = bubbleOf(id);
        const name = choiceName(id, limits);
        return (
          <button
            type="button"
            key={id}
            aria-label={name}
            title={name}
            aria-pressed={id === picked}
            onMouseEnter={() => setPointed(id)}
            onFocus={() => setPointed(id)}
            onClick={() => pick(id)}
          >
            {bubble && (
              <i
                className={classes([
                  'preferences32x32',
                  limits?.icons?.[bubble.name],
                ])}
              />
            )}
            {id === NATURAL && <small>Auto</small>}
          </button>
        );
      })}
    </div>
  );
}
