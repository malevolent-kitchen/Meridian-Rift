// THIS IS AN APHELION UI FILE
import { describe, expect, it } from 'bun:test';

import { randomSettingFor } from './randomization';
import { type CharacterRandomization, RandomSetting } from './types';

const { AntagOnly, Disabled, Enabled } = RandomSetting;
const server = {
  random: { defaults: { hairstyle_name: Enabled, species: Disabled } },
};

const settings = (prefs: CharacterRandomization) => [
  randomSettingFor('hairstyle_name', prefs, server),
  randomSettingFor('species', prefs, server),
];

describe('character randomization', () => {
  it('distinguishes an empty saved list from an empty list of overrides', () => {
    expect(settings({ randomization: [] })).toEqual([Disabled, Disabled]);
    expect(settings({ randomization_overrides: [] })).toEqual([
      Enabled,
      Disabled,
    ]);
  });

  it('decodes the same choices from full saves and overrides', () => {
    for (const hair of [Disabled, AntagOnly, Enabled]) {
      for (const species of [Disabled, AntagOnly, Enabled]) {
        const full = settings({
          randomization: {
            ...(hair === Disabled ? {} : { hairstyle_name: hair }),
            species: species === Disabled ? 0 : species,
          },
        });
        const delta = settings({
          randomization_overrides: {
            ...(hair === Enabled ? {} : { hairstyle_name: hair }),
            ...(species === Disabled ? {} : { species }),
          },
        });
        expect(full).toEqual([hair, species]);
        expect(delta).toEqual(full);
      }
    }
  });

  it('only offers controls for known randomizable fields', () => {
    const prefs = { randomization: { obsolete: Enabled } };
    expect(randomSettingFor('obsolete', prefs, server)).toBeUndefined();
    expect(randomSettingFor('random_body', prefs, server)).toBeUndefined();
    expect(randomSettingFor('random_name', prefs, server)).toBeUndefined();
    expect(randomSettingFor('species', prefs, undefined)).toBeUndefined();
  });
});
