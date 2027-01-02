// THIS IS AN APHELION UI FILE
import { CHARACTER_VIEW_ROWS } from './characterViewRows';

export type PageName =
  | 'identity'
  | 'writing'
  | 'voice'
  | 'round'
  | 'silicon'
  | 'heart';

/** What the server takes as a headshot. */
const HEADSHOT_LINK =
  'The link has to start with https:// and end in .png, .jpg or .jpeg.\nSites that work: Gyazo, Imgbox, Lensdump, Catbox and BYOND (files.byondhome.com).';

type RowKey = { icon: string; label: string; act: string };

export type SettingRow = {
  /** The preference's savefile key. */
  id: string;
  /** {name} stands for the character's first name. */
  label: string;
  does?: string;
  /** Its name on its own, where the label leans on its heading. */
  fullName?: string;
  placeholder?: string;
  /** How it's drawn, where the preference itself doesn't say. */
  look?:
    | 'name'
    | 'area'
    | 'long'
    | 'slider'
    | 'colour'
    | 'picture'
    | 'random'
    | 'menu'
    | 'bubble'
    | 'bars';
  /** A slider's step, where the server's is too fine to drag. */
  step?: number;
  keys?: RowKey[];
  /** The switch it needs. The server leaves this row out while that's off. */
  needs?: string;
  /** The switch it goes off with. It's greyed out while that's off, and keeps what was picked. */
  under?: string;
};

export type SettingSection = {
  heading?: string;
  headingWithoutTts?: string;
  /** Stands at the end of the first column while TTS is down, which leaves that one almost empty. */
  leftWithoutTts?: boolean;
  /** Starts with a cyborg and the button to its editor. */
  cyborgEditor?: boolean;
  rows: SettingRow[];
};

export type SettingBlock = {
  layout?: 'portrait' | 'speech' | 'two' | 'three';
  title?: string;
  icon?: string;
  columns: SettingSection[][];
};

/** The switch the whole heart page hangs on, in the bar over it. */
export const ERP_SWITCH: SettingRow = {
  id: 'master_erp_pref',
  label: 'ERP',
  does: 'Master toggle for all ERP settings.',
};

/** Whether the character directory lists the player. It stands beside the advert. */
export const DIRECTORY_SWITCH: SettingRow = {
  id: 'show_in_directory',
  label: 'Show {name} in directory',
  does: 'Shows your characters in the character directory.',
};

/** Every setting's place, from the top of its page down. One that isn't here shows under "More". */
export const PAGES: Record<PageName, SettingBlock[]> = {
  identity: [
    {
      layout: 'portrait',
      columns: [
        [
          {
            rows: [
              {
                id: 'real_name',
                label: 'Name',
                does: "Your character's name, up to 42 characters.",
                look: 'name',
              },
            ],
          },
        ],
        [
          {
            rows: [
              {
                id: 'custom_species',
                label: 'Species',
                fullName: 'Species name',
                does: "Shown when someone examines you. Left blank, it is your species' own name.",
              },
              {
                id: 'display_gender',
                label: 'Gender',
                does: 'Shown in the character directory.',
              },
              {
                id: 'attraction',
                label: 'Attraction',
                does: 'Who your character is attracted to. Shown in the character directory.',
              },
            ],
          },
        ],
        [
          {
            rows: [
              {
                id: 'age',
                label: 'Age',
                does: "How old your character's body is, not counting cryo-sleep.",
              },
              {
                id: 'chrono_age',
                label: 'Years since birth',
                does: 'How long ago your character was born, counting cryo-sleep.',
              },
              {
                id: 'blood_type',
                label: 'Blood type',
                does: "Your character's blood type.",
              },
            ],
          },
        ],
        [
          {
            rows: [
              {
                id: 'headshot',
                label: 'Headshot',
                does: `A link to a picture, shown next to your flavor text.\n${HEADSHOT_LINK}`,
                placeholder: 'Link to a picture',
              },
            ],
          },
        ],
      ],
    },
    {
      columns: [
        [
          {
            heading: 'Flavor text',
            rows: [
              {
                id: 'flavor_text',
                label: 'Flavor text',
                does: 'What someone sees when they examine you, unless your face is covered.',
                look: 'area',
              },
            ],
          },
        ],
      ],
    },
    {
      layout: 'two',
      columns: [
        [
          {
            heading: 'Also known as',
            rows: [
              {
                id: 'clown_name',
                label: 'As a clown',
                fullName: 'Clown name',
                does: 'Your name while you play a clown.',
              },
              {
                id: 'mime_name',
                label: 'As a mime',
                fullName: 'Mime name',
                does: 'Your name while you play a mime.',
              },
              {
                id: 'operative_alias',
                label: 'As an operative',
                fullName: 'Operative alias',
                does: 'Your alias while you play an operative.',
              },
              {
                id: 'hacker_alias',
                label: 'As a bitrunner',
                fullName: 'Bitrunner handle',
                does: 'Your handle while you play a bitrunner.',
              },
              {
                id: 'human_name',
                label: 'As a human',
                fullName: 'Human name',
                does: "Your name in jobs that only allow humans, if this character isn't one.",
              },
            ],
          },
        ],
        [
          {
            heading: 'As the chaplain',
            rows: [
              {
                id: 'religion_name',
                label: 'Religion',
                does: 'What you preach while you play the chaplain.',
              },
              {
                id: 'deity_name',
                label: 'Deity',
                does: 'The god you preach about while you play the chaplain.',
              },
              {
                id: 'bible_name',
                label: 'Holy book',
                does: 'The name of the book you carry while you play the chaplain.',
              },
            ],
          },
        ],
      ],
    },
  ],
  writing: [
    {
      columns: [
        [
          {
            heading: 'About you',
            rows: [
              {
                id: 'character_ad',
                label: 'Character advert',
                placeholder:
                  'How to approach your character, for anyone interested.',
              },
              {
                id: 'ooc_notes',
                label: 'OOC notes',
                does: 'Anyone who opens your profile. Player to player, not in character.',
                placeholder:
                  'Anything you want other players to know about you.',
              },
              {
                id: 'custom_species_lore',
                label: 'Species lore',
                does: 'Anyone who opens your profile, once you give your species its own name.',
                placeholder: 'What sets your own species apart.',
              },
              {
                id: 'background_info',
                label: 'Background',
                fullName: 'Background',
                does: 'Only you and ghosts.',
                placeholder: 'Notes for yourself on who your character is.',
              },
              {
                id: 'exploitable_info',
                label: 'Exploitable',
                fullName: 'Exploitable information',
                does: 'Certain antagonists, and ghosts.',
                placeholder:
                  'Weaknesses, history and antagonist preferences, in or out of character.',
              },
            ],
          },
          {
            heading: 'Records',
            rows: [
              {
                id: 'general_record',
                label: 'General',
                fullName: 'General record',
                does: 'Anyone with access to records.',
                placeholder:
                  'Employment, qualifications and other general facts.',
              },
              {
                id: 'medical_record',
                label: 'Medical',
                fullName: 'Medical record',
                does: 'Anyone with medical access.',
                placeholder:
                  'Medical history, prescriptions, do-not-revive orders.',
              },
              {
                id: 'security_record',
                label: 'Security',
                fullName: 'Security record',
                does: 'Anyone with security access.',
                placeholder: 'Criminal record and arrest history.',
              },
            ],
          },
        ],
      ],
    },
  ],
  voice: [
    {
      layout: 'speech',
      columns: [
        [
          {
            heading: 'Chat',
            rows: [
              {
                id: 'ic_chat_color',
                label: 'Message colour',
                does: 'The color of your runechat messages.',
                look: 'colour',
              },
              {
                id: 'speech_bubble',
                label: 'Typing bubble',
                look: 'bubble',
              },
            ],
          },
        ],
      ],
    },
    {
      layout: 'two',
      columns: [
        [
          {
            heading: 'Text to Speech (TTS)',
            headingWithoutTts: 'Voice',
            rows: [
              {
                id: 'voice_type',
                label: 'Voice type',
                does: 'What others hear when you speak: Text to Speech (TTS), a bark, or nothing.',
              },
              {
                id: 'tts_voice',
                label: 'TTS voice',
                does: 'Your voice in Text to Speech (TTS).',
                keys: [
                  {
                    icon: 'play',
                    label: 'Play it',
                    act: 'play_voice',
                  },
                  {
                    icon: 'robot',
                    label: 'Play it as a robot',
                    act: 'play_voice_robot',
                  },
                  {
                    icon: 'leaf',
                    label: 'Play the TTS blips',
                    act: 'play_blips',
                  },
                ],
              },
              {
                id: 'tts_voice_pitch',
                label: 'TTS pitch',
                does: 'Makes your TTS voice higher or lower.',
                look: 'slider',
                step: 1,
              },
            ],
          },
          {
            heading: 'TTS blips',
            rows: [
              {
                id: 'tts_blip_base',
                label: 'TTS blips',
                does: 'The kind of blips that play instead of your TTS voice.',
              },
              {
                id: 'tts_blip_number',
                label: 'Which TTS blips',
                does: 'Which of the four blips of that kind you use.',
                look: 'slider',
              },
            ],
          },
        ],
        [
          {
            heading: 'Laugh and scream',
            rows: [
              {
                id: 'character_laugh',
                label: 'Laugh',
                does: 'Plays with the laugh emote.',
                keys: [
                  {
                    icon: 'play',
                    label: 'Play it',
                    act: 'play_laugh_preview',
                  },
                ],
              },
              {
                id: 'character_scream',
                label: 'Scream',
                does: 'Plays with the scream emote.',
                keys: [
                  {
                    icon: 'play',
                    label: 'Play it',
                    act: 'play_scream_preview',
                  },
                ],
              },
            ],
          },
          {
            heading: 'Bark',
            leftWithoutTts: true,
            rows: [
              {
                id: 'blooper_speech',
                label: 'Sound',
                fullName: 'Bark sound',
                does: 'The short sound that plays as you speak.',
                keys: [
                  {
                    icon: 'play',
                    label: 'Play it',
                    act: 'play_blooper',
                  },
                ],
              },
              {
                id: 'blooper_speech_pitch',
                label: 'Pitch',
                fullName: 'Bark pitch',
                does: 'Lower is deeper.',
                look: 'slider',
                step: 0.1,
              },
              {
                id: 'blooper_pitch_range',
                label: 'Range',
                fullName: 'Bark range',
                does: 'How much the pitch changes while you speak.',
                look: 'slider',
                step: 0.1,
              },
              {
                id: 'blooper_speech_speed',
                label: 'Speed',
                fullName: 'Bark speed',
                does: 'Lower is faster.',
                look: 'slider',
                step: 1,
              },
              {
                id: 'fallback_to_blooper',
                label: 'If TTS is down',
                fullName: 'Bark if TTS is down',
                does: "Plays barks when TTS isn't working.",
              },
            ],
          },
        ],
      ],
    },
  ],
  round: [
    {
      layout: 'two',
      columns: [
        [
          {
            heading: 'Misc settings',
            rows: [
              {
                id: 'loadout_override_preference',
                label: 'Job items',
                does: "What happens to your job's item when a loadout item takes its slot.",
              },
              {
                id: 'pda_theme',
                label: 'PDA theme',
                does: 'How your PDA looks.',
              },
              {
                id: 'pda_ringtone',
                label: 'PDA ringtone',
                does: 'What your PDA says when it rings.',
              },
              {
                id: 'playtime_reward_cloak',
                label: 'Gamer cloak',
                does: 'Start with the gamer cloak, the reward for 5,000 hours of play.',
              },
              {
                id: 'green_pin',
                label: 'Newbie pin',
                does: 'Start with the green newbie pin.',
              },
              {
                id: 'prefered_security_department',
                label: 'Security department',
                does: 'The department you guard as a security officer.',
              },
              {
                id: 'prisoner_crime',
                label: "Prisoner's crime",
                does: 'Added to your records as the reason for your arrest.',
              },
              {
                id: 'persistent_scars',
                label: 'Keep scars',
                does: 'Scars stay between rounds if you survive to the end.',
              },
              {
                id: 'birthday_opt_out',
                label: 'Skip birthdays',
                does: 'The Employee Birthday station trait never picks you.',
              },
            ],
          },
        ],
        [
          {
            heading: 'Antagonist involvement',
            rows: [
              {
                id: 'antag_opt_in_status_pref',
                label: 'As a target',
                fullName: 'Antagonist target',
                does: 'Whether antagonists can get you as a target, and how far they may go.',
              },
              {
                id: 'conflict_opt_in_status_pref',
                label: 'In a conflict',
                fullName: 'Conflict',
                does: 'How involved you want to be when antagonists cause trouble.',
              },
              {
                id: 'uplink_loc',
                label: 'Uplink',
                does: 'Where your uplink is, if you get one.',
              },
              {
                id: 'operative_species',
                label: 'Human operative',
                does: 'You are always a human when you play an operative.',
              },
            ],
          },
          {
            heading: 'Random',
            rows: [
              {
                id: 'random_body',
                label: 'Random body',
                does: 'Gives you a random look each round. You can keep the parts you want.',
                look: 'random',
              },
              {
                id: 'random_name',
                label: 'Random name',
                does: 'Gives you a random name each round.',
                look: 'random',
              },
              {
                id: 'random_species',
                label: 'Random species',
                does: 'Gives you a random species each round.',
                look: 'random',
              },
              {
                id: 'random_hardcore',
                label: 'Hardcore random',
                does: 'Play a random character to earn hardcore points.',
              },
            ],
          },
        ],
      ],
    },
  ],
  silicon: [
    {
      layout: 'three',
      columns: [
        [
          {
            heading: 'Cyborg',
            cyborgEditor: true,
            rows: [
              {
                id: 'cyborg_name',
                label: 'Name',
                fullName: 'Cyborg name',
                does: 'Your name while you play a cyborg.',
              },
              {
                id: 'custom_species_silicon',
                label: 'Model name',
                fullName: 'Cyborg model name',
                does: "Shown when someone examines you. Left blank, it is the model's own name.",
                placeholder: '',
              },
              {
                id: 'cyborg_size',
                label: 'Body size',
                fullName: 'Cyborg body size',
                does: 'Small models cannot go below 1. Wide and tall ones stop at 1.6.',
              },
            ],
          },
        ],
        [
          {
            heading: 'AI',
            rows: [
              {
                id: 'preferred_ai_core_display',
                label: 'Core',
                fullName: 'AI core',
                does: 'The picture on your AI core.',
                look: 'picture',
              },
              {
                id: 'preferred_ai_emote_display',
                label: 'Screens',
                fullName: 'AI screens',
                does: "The face you show on the station's status screens.",
                look: 'picture',
              },
              {
                id: 'preferred_ai_hologram_display',
                label: 'Hologram',
                fullName: 'AI hologram',
                does: 'The form you take when you use a holopad.',
                look: 'picture',
              },
              {
                id: 'ai_name',
                label: 'Name',
                fullName: 'AI name',
                does: 'Your name while you play the AI.',
              },
            ],
          },
        ],
        [
          {
            rows: [
              {
                id: 'silicon_gender',
                label: 'Pronouns',
                fullName: 'Silicon pronouns',
                does: 'Pronouns while you play a cyborg or the AI.',
              },
              {
                id: 'brain_type',
                label: 'Brain',
                fullName: 'Silicon brain',
                does: 'The brain inside a silicon or synthetic body.',
              },
              {
                id: 'silicon_headshot',
                label: 'Headshot',
                fullName: 'Silicon headshot',
                does: `A link to a picture, used while you play a cyborg or the AI.\n${HEADSHOT_LINK}`,
                placeholder: 'Link to a picture',
              },
              {
                id: 'drone_name',
                label: 'As a drone',
                fullName: 'Drone name',
                does: 'Your name while you play a drone.',
              },
            ],
          },
        ],
      ],
    },
    {
      layout: 'two',
      columns: [
        [
          {
            heading: 'Flavor text',
            rows: [
              {
                id: 'silicon_flavor_text',
                label: 'Flavor text',
                fullName: 'Silicon flavor text',
                does: 'What someone sees when they examine you while you play a cyborg or the AI.',
                look: 'area',
              },
            ],
          },
        ],
        [
          {
            heading: 'Other text',
            rows: [
              {
                id: 'custom_species_lore_silicon',
                label: 'Model lore',
                fullName: 'Cyborg model lore',
                does: 'Shown once you set a model name.',
                look: 'long',
              },
              {
                id: 'ooc_notes_silicon',
                label: 'OOC notes',
                fullName: 'Silicon OOC notes',
                does: 'Player to player. Left blank, your usual OOC notes are used.',
                placeholder: 'Uses your own',
                look: 'long',
              },
            ],
          },
        ],
      ],
    },
  ],
  heart: [
    {
      layout: 'two',
      title: 'This character',
      icon: 'user',
      columns: [
        [
          {
            heading: 'Status',
            rows: [
              {
                id: 'erp_status_pref',
                label: 'ERP',
                fullName: 'ERP status',
                does: "Shows other players if you're open to ERP. Pick No to be left out of it.",
              },
              {
                id: 'erp_status_pref_nc',
                label: 'Non-con',
                fullName: 'Non-con status',
                does: "Shows other players if you're okay with this.",
              },
              {
                id: 'erp_status_pref_v',
                label: 'Vore',
                fullName: 'Vore status',
                does: "Shows other players if you're okay with this.",
              },
              {
                id: 'erp_status_pref_hypnosis',
                label: 'Hypnosis',
                fullName: 'Hypnosis status',
                does: "Shows other players if you're okay with this.",
              },
              {
                id: 'erp_status_pref_mechanics',
                label: 'Mechanics',
                fullName: 'ERP mechanics',
                does: 'Whether you want it roleplayed, handled by the game, or both.',
              },
            ],
          },
          {
            heading: 'Knotting',
            rows: [
              {
                id: 'has_knot',
                label: 'Has a knot',
                does: 'Climaxing inside a partner who allows knotting ties you together for a while.',
              },
              {
                id: 'knotting_receive',
                label: 'Allow knotting',
                does: 'Partners with a knot can tie you to them.',
              },
            ],
          },
          {
            heading: 'Taste and smell',
            rows: [
              {
                id: 'custom_taste',
                label: 'Taste',
                does: 'Shown to someone who licks you.',
              },
              {
                id: 'custom_smell',
                label: 'Smell',
                does: 'Shown to someone who smells you.',
              },
            ],
          },
        ],
        [
          {
            heading: 'Flavor text, NSFW',
            rows: [
              {
                id: 'flavor_text_nsfw',
                label: 'Flavor text, NSFW',
                does: 'Like your flavor text, but a reader has to click the NSFW tab to see it.',
                look: 'area',
              },
            ],
          },
          {
            heading: 'Other text',
            rows: [
              {
                id: 'ooc_notes_nsfw',
                label: 'OOC notes, NSFW',
                does: 'Like your OOC notes, but a reader has to click the NSFW tab to see them.',
                look: 'long',
              },
              {
                id: 'silicon_flavor_text_nsfw',
                label: 'Flavor text as a silicon',
                does: 'Your NSFW flavor text while you play a cyborg or the AI.',
                fullName: 'Flavor text as a silicon, NSFW',
                look: 'long',
              },
            ],
          },
          {
            heading: 'Arousal',
            rows: [
              {
                id: 'low_arousal_text',
                label: 'Slightly aroused',
                does: 'Shown when someone examines you.',
              },
              {
                id: 'medium_arousal_text',
                label: 'Aroused',
                does: 'Shown when someone examines you.',
              },
              {
                id: 'high_arousal_text',
                label: 'Highly aroused',
                does: 'Shown when someone examines you.',
              },
            ],
          },
        ],
      ],
    },
    {
      columns: [
        [
          {
            heading: 'Censor bars',
            rows: [
              {
                id: 'censor_look',
                label: 'Censor bars',
                does: "If a player has opted into hiding a certain anatomical sprite, this is what they'll see instead.",
                look: 'bars',
              },
            ],
          },
        ],
      ],
    },
    {
      layout: 'two',
      title: 'All your characters',
      icon: 'users',
      columns: [
        [
          {
            heading: 'Take part in',
            rows: [
              {
                id: 'erp_pref',
                label: 'Interactions',
                does: 'Turns on ERP interactions and arousal for you.',
                fullName: 'Erotic roleplay interaction',
              },
              {
                id: 'erp_sexuality_pref',
                label: 'Sexuality filter',
                does: "Hides interactions that don't match your sexuality.",
                fullName: 'Sexuality preference',
              },
              {
                id: 'sextoy_pref',
                label: 'Sex toys',
                does: "Lets you wear sex toys and lets others use them on you. Turning this off removes any you're wearing.",
                fullName: 'Sex toy interaction',
              },
              {
                id: 'aphro_pref',
                label: 'Aphrodisiacs',
                does: 'Lets aphrodisiacs affect you.',
              },
              {
                id: 'bimbofication_pref',
                label: 'Bimbofication',
                does: 'Lets a hexacrocin overdose bimbofy you.',
              },
              {
                id: 'chastity_pref',
                label: 'Chastity devices',
                does: 'Lets chastity devices be put on you.',
              },
              {
                id: 'chastity_key_only_pref',
                label: 'Chastity: key only',
                does: "Chastity devices on you need their key. The lock can't be picked.",
              },
              {
                id: 'scent_transfer_give_pref',
                label: 'Leaving your scent',
                does: 'Leaves your scent on partners who allow it. It fades or washes off.',
                fullName: 'Scent transfer: give',
              },
              {
                id: 'scent_transfer_receive_pref',
                label: 'Taking on scents',
                does: 'Lets partners leave their scent on you. It fades or washes off.',
                fullName: 'Scent transfer: receive',
              },
            ],
          },
          {
            heading: 'Belly',
            rows: [
              {
                id: 'erp_enable_belly',
                label: 'Bellies',
                does: 'Turns on the belly system. Turning it off releases anyone inside and hides bellies and their sounds.',
                fullName: 'Belly preferences',
              },
              {
                id: 'erp_belly_button',
                label: 'Belly menu',
                does: 'Opens the belly settings.',
                look: 'menu',
                needs: 'erp_enable_belly',
              },
            ],
          },
          {
            heading: 'Drugs may',
            rows: [
              {
                id: 'breast_enlargement_pref',
                label: 'Grow your breasts',
                does: 'Drugs can make your breasts grow.',
                fullName: 'Breast enlargement',
              },
              {
                id: 'breast_shrinkage_pref',
                label: 'Shrink your breasts',
                does: 'Drugs can make your breasts shrink.',
                fullName: 'Breast shrinkage',
              },
              {
                id: 'butt_enlargement_pref',
                label: 'Grow your butt',
                does: 'Drugs can make your butt grow.',
                fullName: 'Butt enlargement',
              },
              {
                id: 'penis_enlargement_pref',
                label: 'Grow your penis',
                does: 'Drugs can make your penis and testicles grow.',
                fullName: 'Penis enlargement',
              },
              {
                id: 'penis_shrinkage_pref',
                label: 'Shrink your penis',
                does: 'Drugs can make your penis and testicles shrink.',
                fullName: 'Penis shrinkage',
              },
              {
                id: 'new_genitalia_growth_pref',
                label: 'Give you new parts',
                does: 'Drugs can grow genitals you do not have.',
                fullName: 'New genitalia growth',
              },
              {
                id: 'genitalia_removal_pref',
                label: 'Take parts away',
                does: 'Drugs can remove genitals you have.',
                fullName: 'Genitalia removal',
              },
              {
                id: 'gender_change_pref',
                label: 'Change your gender',
                does: 'Drugs can change your gender, and your body shape with it.',
                fullName: 'Forced gender change',
              },
            ],
          },
        ],
        [
          {
            heading: 'Sprites you see',
            rows: [
              ...CHARACTER_VIEW_ROWS,
              {
                id: 'see_cyborg_genitalia',
                label: 'Cyborg anatomy',
                does: "Turn this off to hide cyborgs' genitals on your screen.",
                fullName: 'Show cyborg anatomy',
              },
            ],
          },
          {
            heading: 'You hear',
            rows: [
              {
                id: 'erp_sounds_pref',
                label: 'Interactions',
                does: 'The sounds of ERP interactions and emotes.',
                fullName: 'ERP sounds',
              },
              {
                id: 'sextoy_sounds_pref',
                label: 'Sex toys',
                does: 'The sounds sex toys make.',
                fullName: 'Sex toy sounds',
              },
            ],
          },
          {
            heading: 'Automatic',
            rows: [
              {
                id: 'autocum_pref',
                label: 'Auto-climax',
                does: 'Climax automatically. Turn this off to do it manually.',
              },
              {
                id: 'autoemote_pref',
                label: 'Auto-emote',
                does: 'Moan, blush and so on automatically. Turn this off to do it manually.',
              },
            ],
          },
        ],
      ],
    },
  ],
};
