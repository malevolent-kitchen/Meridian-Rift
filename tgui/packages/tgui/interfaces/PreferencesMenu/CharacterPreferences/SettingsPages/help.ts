// THIS IS AN APHELION UI FILE
import type { SettingRow } from './rows';

/** What a choice means, where its name doesn't say it. */
const MEANINGS: Record<string, string[]> = {
  antag_opt_in_status_pref: [
    'Antagonists never get you as a target.',
    'You can be a target, for goals that are usually not lethal.',
    'You can be a target for lethal goals too.',
    'You can be a target for being taken out of the round.',
  ],
  conflict_opt_in_status_pref: [
    'You stay out of trouble, and others leave you out of it.',
    'You accept conflict that serves the story.',
    'You invite situations that may well kill you, but not take you out of the round.',
    'You do not mind if, or how, you live or die.',
  ],
};

/** Why a status or the switch it needs does nothing for now. */
function idleStatus(id: string, values: Record<string, unknown>) {
  const status = values.erp_status_pref;
  return ['erp_status_pref', 'erp_pref'].includes(id) &&
    status !== undefined &&
    status !== 'No' &&
    !values.erp_pref
    ? `Your status says "${status}", but interactions are off.`
    : undefined;
}

/** What a setting does, and under that what the choice made means. */
export function helpFor(
  { id, does }: SettingRow,
  values: Record<string, unknown>,
) {
  const lines = [
    does,
    MEANINGS[id]?.[Number(values[id])],
    idleStatus(id, values),
  ];
  return lines.filter(Boolean).join('\n');
}
