// THIS IS AN APHELION UI FILE

/** Text as BYOND writes it over a head: its soft corners, its outline and its letters. */
type Words = { soft: string; solid: string; letters: string };

export const HELLO_WORLD: Words = {
  soft: 'M0 0h3v3h1v-3h3v2h4v-2h5v2h4v1h1v5h-1v1h-16v-3h-1v3h-3zm38 0h3v2h2v-2h3v6h2v3h-10v-4h-1v1h-1v3h-7v-1h-1v1h-5v-1h-1v-6h3v1h1v-1h12z',
  solid:
    'M1 0h1v1h1v2h1v-2h1v-1h1v1h1v2h1v-1h2v1h1v-2h1v-1h3v1h1v2h1v-1h2v1h1v1h1v3h-1v1h-1v1h-2v-1h-2v1h-7v-1h-2v1h-1v-1h-1v-2h-1v2h-1v1h-1v-1h-1v-7h1zm38 0h1v1h1v2h1v-1h1v-1h1v-1h1v1h1v5h1v1h1v1h-3v1h-3v-1h-2v1h-1v-1h-1v-3h-2v3h-1v1h-1v-1h-2v1h-2v-1h-3v1h-3v-1h-1v-1h-1v-4h1v-1h1v1h3v-1h1v1h2v-1h2v1h2v-1h4v-1h1z',
  letters:
    'M1 1h1v3h3v-3h1v7h-1v-3h-3v3h-1zm11 0h1v7h-1zm2 0h1v7h-1zm25 0h1v7h-1zm5 0h1v7h-3v-1h2v-3h-2v-1h2zm-36 2h2v1h-2zm9 0h2v1h-2zm6 0h1v4h-1zm4 0h1v4h-1zm3 0h2v1h-2zm4 0h1v1h1v1h-1v3h-1zm2 0h2v1h-2zm-29 1h1v1h2v-1h1v2h-3v1h-1zm9 0h1v3h-1zm3 0h1v3h-1zm6 0h1v3h-1zm4 0h1v3h-1zm3 0h1v3h-1zm9 0h1v3h-1zm-33 3h3v1h-3zm9 0h2v1h-2zm7 0h1v1h-1zm2 0h1v1h-1zm4 0h2v1h-2z',
};

/** How a line ends. It's in the middle over the tile, so the end also says how far left of that it starts. */
export type End = Words & { left: number };

type Turn = {
  /** What brings the bubble's picture. */
  when: string;
  /** Nobody says anything while they think. */
  end?: End;
};

/** The four pictures of a bubble, by the number at the end of their icon states. */
export const TURNS: Turn[] = [
  {
    when: 'Typing or a plain message',
    end: {
      left: 9,
      soft: '',
      solid: 'M45 8h2v1h-2z',
      letters: 'M46 7h1v1h-1z',
    },
  },
  {
    when: 'Message ending in ?',
    end: {
      left: 10,
      soft: 'M46 0h4v1h1v4h-1v1h-1v3h-1v-3h-2v-2h1v-1h-1z',
      solid:
        'M45 0h4v1h1v1h1v2h-1v1h-1v3h-1v-1h-1v-1h-1v-1h1v-1h1v-1h-2v-2h-1zm2 8h1v1h-1z',
      letters:
        'M46 1h3v1h-3zm3 1h1v2h-1zm-1 2h1v1h-1zm-1 1h1v1h-1zm0 2h1v1h-1z',
    },
  },
  {
    when: 'Message ending in !',
    end: {
      left: 9,
      soft: 'M46 0h2v6h-2z',
      solid: 'M45 0h2v1h1v6h-1v-1h-1v-5h-1zm0 8h2v1h-2z',
      letters: 'M46 1h1v5h-1zm0 6h1v1h-1z',
    },
  },
  { when: 'Chat open, not typing' },
];

/** How long each turn stands, in tenths of a second: as long as speech does in the game. */
export const TURN = 30;
