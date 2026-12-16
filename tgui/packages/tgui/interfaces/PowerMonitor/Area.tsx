import { Box, ColorBox, Icon } from 'tgui-core/components';
import { toFixed } from 'tgui-core/math';

export function powerRank(str: string): number {
  const unit = String(str.split(' ')[1]).toLowerCase();
  return ['w', 'kw', 'mw', 'gw'].indexOf(unit);
}

type AreaChargeProps = {
  charge: number;
  charging: number;
};

const NOT_CHARGING = 0;
const CHARGING = 1;
const CHARGED = 2;

export function AreaCharge({ charging, charge }: AreaChargeProps) {
  let name = 'battery-full';
  let color = charging === CHARGED ? 'green' : undefined;
  if (charging === CHARGING) {
    name = 'bolt';
    color = 'yellow';
  } else if (charging === NOT_CHARGING) {
    name = charge > 50 ? 'battery-half' : 'battery-quarter';
    color = charge > 50 ? 'yellow' : 'red';
  }

  return (
    <>
      <Icon width="18px" textAlign="center" name={name} color={color} />
      <Box inline width="36px" textAlign="right">
        {`${toFixed(charge)}%`}
      </Box>
    </>
  );
}

export function AreaStatusCell({ status }: { status: number }) {
  const power = Boolean(status & 2);
  const mode = Boolean(status & 1);
  return (
    <td
      className="Table__cell text-center"
      title={`${power ? 'On' : 'Off'} [${mode ? 'auto' : 'manual'}]`}
    >
      <ColorBox
        color={power ? 'good' : 'bad'}
        content={mode ? undefined : 'M'}
      />
    </td>
  );
}
