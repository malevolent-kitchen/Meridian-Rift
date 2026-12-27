export const ANTAG2COLOR = {
  Abductors: 'pink',
  'Ash Walkers': 'olive',
  Biohazards: 'brown',
  'Bounty Hunters': 'yellow',
  CentCom: 'teal',
  'Digital Anomalies': 'teal',
  'Emergency Response Team': 'teal',
  'Escaped Fugitives': 'orange',
  'Xenomorph Infestation': 'violet',
  'Spacetime Aberrations': 'white',
  'Deviant Crew': 'white',
  'Invasive Overgrowth': 'green',
} as const;

type Department = {
  color: string;
  trims: string[];
};

export const DEPARTMENT2COLOR: Record<string, Department> = {
  cargo: {
    color: 'brown',
    /* // @mod REMOVAL START
    trims: ['Bitrunner', 'Cargo Technician', 'Shaft Miner', 'Quartermaster'],
    */ // @mod REMOVAL END
    // @mod ADDITION START
    trims: [
      'Bitrunner',
      'Cargo Technician',
      'Customs Agent',
      'Shaft Miner',
      'Quartermaster',
    ],
    // @mod ADDITION END
  },
  command: {
    color: 'blue',
    /* // @mod REMOVAL START
    trims: ['Captain', 'Head of Personnel'],
    */ // @mod REMOVAL END
    // @mod ADDITION START
    trims: [
      'Captain',
      'Head of Personnel',
      'Astraeus Federation Consultant',
      'Blueshield',
    ],
    // @mod ADDITION END
  },
  engineering: {
    color: 'orange',
    /* // @mod REMOVAL START
    trims: ['Atmospheric Technician', 'Chief Engineer', 'Station Engineer'],
    */ // @mod REMOVAL END
    // @mod ADDITION START
    trims: [
      'Atmospheric Technician',
      'Chief Engineer',
      'Engineering Guard',
      'Station Engineer',
      'Telecomms Specialist',
    ],
    // @mod ADDITION END
  },
  medical: {
    color: 'teal',
    trims: [
      'Chemist',
      'Chief Medical Officer',
      'Coroner',
      'Medical Doctor',
      'Paramedic',
      'Orderly', // @mod ADDITION
      'Virologist', // @mod ADDITION
    ],
  },
  science: {
    color: 'pink',
    /* // @mod REMOVAL START
    trims: ['Geneticist', 'Research Director', 'Roboticist', 'Scientist'],
    */ // @mod REMOVAL END
    // @mod ADDITION START
    trims: [
      'Geneticist',
      'Research Director',
      'Roboticist',
      'Science Guard',
      'Scientist',
    ],
    // @mod ADDITION END
  },
  security: {
    color: 'red',
    /* // @mod REMOVAL START
    trims: ['Detective', 'Head of Security', 'Security Officer', 'Warden'],
    */ // @mod REMOVAL END
    // @mod ADDITION START
    trims: [
      'Corrections Officer',
      'Detective',
      'Head of Security',
      'Security Officer',
      'Warden',
    ],
    // @mod ADDITION END
  },
  service: {
    color: 'green',
    trims: [
      'Bartender',
      'Botanist',
      'Chaplain',
      'Chef',
      'Clown',
      'Cook',
      'Curator',
      'Janitor',
      'Lawyer',
      'Mime',
      'Psychologist',
      'Barber', // @mod ADDITION
      'Service Guard', // @mod ADDITION
    ],
  },
};

export const THREAT = {
  Low: 1,
  Medium: 5,
  High: 8,
} as const;

export const HEALTH = {
  Good: 69, // nice
  Average: 19,
  Bad: 0,
  Crit: -30,
  Dead: -100,
  Ruined: -200,
} as const;

export const VIEWMODE = {
  Health: 'heart',
  Orbiters: 'ghost',
  Department: 'id-badge',
} as const;
