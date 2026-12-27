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
    /* // @mod REMOVE START
    trims: ['Bitrunner', 'Cargo Technician', 'Shaft Miner', 'Quartermaster'],
    */ // @mod REMOVE END
    // @mod ADD START
    trims: [
      'Bitrunner',
      'Cargo Technician',
      'Customs Agent',
      'Shaft Miner',
      'Quartermaster',
    ],
    // @mod ADD END
  },
  command: {
    color: 'blue',
    /* // @mod REMOVE START
    trims: ['Captain', 'Head of Personnel'],
    */ // @mod REMOVE END
    // @mod ADD START
    trims: [
      'Captain',
      'Head of Personnel',
      'Astraeus Federation Consultant',
      'Blueshield',
    ],
    // @mod ADD END
  },
  engineering: {
    color: 'orange',
    /* // @mod REMOVE START
    trims: ['Atmospheric Technician', 'Chief Engineer', 'Station Engineer'],
    */ // @mod REMOVE END
    // @mod ADD START
    trims: [
      'Atmospheric Technician',
      'Chief Engineer',
      'Engineering Guard',
      'Station Engineer',
      'Telecomms Specialist',
    ],
    // @mod ADD END
  },
  medical: {
    color: 'teal',
    trims: [
      'Chemist',
      'Chief Medical Officer',
      'Coroner',
      'Medical Doctor',
      'Paramedic',
      'Orderly', // @mod ADD
      'Virologist', // @mod ADD
    ],
  },
  science: {
    color: 'pink',
    /* // @mod REMOVE START
    trims: ['Geneticist', 'Research Director', 'Roboticist', 'Scientist'],
    */ // @mod REMOVE END
    // @mod ADD START
    trims: [
      'Geneticist',
      'Research Director',
      'Roboticist',
      'Science Guard',
      'Scientist',
    ],
    // @mod ADD END
  },
  security: {
    color: 'red',
    /* // @mod REMOVE START
    trims: ['Detective', 'Head of Security', 'Security Officer', 'Warden'],
    */ // @mod REMOVE END
    // @mod ADD START
    trims: [
      'Corrections Officer',
      'Detective',
      'Head of Security',
      'Security Officer',
      'Warden',
    ],
    // @mod ADD END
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
      'Barber', // @mod ADD
      'Service Guard', // @mod ADD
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
