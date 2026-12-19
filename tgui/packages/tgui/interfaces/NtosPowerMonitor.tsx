import { NtosWindow } from '../layouts';
import { monitorSize, PowerMonitorContent } from './PowerMonitor'; // APHELION EDIT CHANGE - POWER_MONITOR - ORIGINAL: import { PowerMonitorContent } from './PowerMonitor';

/* // APHELION EDIT REMOVAL START - POWER_MONITOR
export const NtosPowerMonitor = (props) => {
  return (
    <NtosWindow width={550} height={700}>
      <NtosWindow.Content>
        <PowerMonitorContent />
      </NtosWindow.Content>
    </NtosWindow>
  );
};
*/ // APHELION EDIT REMOVAL END - POWER_MONITOR
// APHELION EDIT ADDITION START - POWER_MONITOR
export function NtosPowerMonitor() {
  return (
    <NtosWindow {...monitorSize}>
      <NtosWindow.Content>
        <PowerMonitorContent />
      </NtosWindow.Content>
    </NtosWindow>
  );
}
// APHELION EDIT ADDITION END - POWER_MONITOR
