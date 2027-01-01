import { CheckboxInput, type FeatureToggle } from '../../base';

export const sound_eating: FeatureToggle = {
  name: 'Enable eating and drinking sounds',
  category: 'SOUND',
  description:
    'When enabled, hear eating and drinking sounds when appropriate.',
  component: CheckboxInput,
};

export const sound_heartbeat: FeatureToggle = {
  name: 'Enable heartbeat sounds',
  category: 'SOUND',
  description:
    'Hear heartbeats in critical condition, during heart attacks, and near Lavaland tendrils.',
  component: CheckboxInput,
};

export const sound_loopalarm: FeatureToggle = {
  name: 'Enable looping alert level sounds',
  category: 'SOUND',
  description:
    'When enabled, hear looping alarms.',
  component: CheckboxInput,
};

export const sound_lobby_join_continue: FeatureToggle = {
  name: 'Lobby music persists after joining',
  category: 'SOUND',
  description:
    'When enabled, lobby music will continue playing after observing or joining. Feel the rhythm!',
  component: CheckboxInput,
};
