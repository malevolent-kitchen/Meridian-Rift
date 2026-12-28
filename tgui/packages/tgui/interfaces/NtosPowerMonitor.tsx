import { NtosWindow } from '../layouts';
import { monitorSize, PowerMonitorContent } from './PowerMonitor'; // @mod WAS - POWER_MONITOR: import { PowerMonitorContent } from './PowerMonitor';

/* // @mod REMOVAL START - POWER_MONITOR
export const NtosPowerMonitor = (props) => {
  return (
    <NtosWindow width={550} height={700}>
      <NtosWindow.Content>
        <PowerMonitorContent />
      </NtosWindow.Content>
    </NtosWindow>
  );
};
*/ // @mod REMOVAL END - POWER_MONITOR
// @mod ADDITION START - POWER_MONITOR
export function NtosPowerMonitor() {
  return (
    <NtosWindow {...monitorSize}>
      <NtosWindow.Content>
        <PowerMonitorContent />
      </NtosWindow.Content>
    </NtosWindow>
  );
}
// @mod ADDITION END - POWER_MONITOR
