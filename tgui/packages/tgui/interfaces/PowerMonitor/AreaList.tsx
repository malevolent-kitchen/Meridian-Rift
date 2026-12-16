import { memo, useState } from 'react';
import { Button, Input, Table, Tooltip } from 'tgui-core/components';
import { formatPower } from 'tgui-core/format';
import { createSearch } from 'tgui-core/string';
import { AreaCharge, AreaStatusCell } from './Area';
import {
  type AreaEntry,
  areaRows,
  byDraw,
  type Grid,
  pinTarget,
  type Readings,
  type Target,
} from './model';
import { DeviceIcon } from './PowerIcons';

type Props = {
  grid: Grid;
  readings: Readings;
  locate: (target: Target) => void;
};

const channels = [
  ['Eqp', 'Equipment'],
  ['Lgt', 'Lighting'],
  ['Env', 'Environment'],
];
const draw = { label: 'Draw', compare: byDraw };
const sorts = [
  {
    label: 'Name',
    compare: (a: AreaEntry, b: AreaEntry) => a.pin[0].localeCompare(b.pin[0]),
  },
  {
    label: 'Charge',
    compare: (a: AreaEntry, b: AreaEntry) => a.charge - b.charge,
  },
  draw,
];

type RowProps = Omit<AreaEntry, 'index'> & Pick<Props, 'locate'>;
const Charge = memo(AreaCharge);

const Channels = memo(function Channels({ modes }: { modes: number }) {
  return channels.map(([label], i) => (
    <AreaStatusCell key={label} status={(modes >> (2 * i)) & 3} />
  ));
});

// The server sends fresh arrays even for APCs whose readings have not changed.
const AreaRow = memo(function AreaRow({
  pin,
  charge,
  watts,
  modes,
  locate,
}: RowProps) {
  return (
    <Table.Row className="candystripe">
      <Table.Cell>
        <button
          className="PowerMonitor__link"
          onClick={() => locate(pinTarget(pin))}
        >
          <DeviceIcon kind="APC" />
          {pin[0]}
        </button>
      </Table.Cell>
      <Table.Cell textAlign="right" nowrap>
        <Charge charge={charge} charging={modes & 3} />
      </Table.Cell>
      <Table.Cell textAlign="right" nowrap>
        {formatPower(watts)}
      </Table.Cell>
      <Channels modes={modes >> 2} />
    </Table.Row>
  );
});

export function AreaList({ grid, readings, locate }: Props) {
  const [sort, setSort] = useState(draw);
  const [query, setQuery] = useState('');
  const areas = areaRows(grid, readings)
    .filter(createSearch(query, ({ pin }) => pin[0]))
    .sort(sort.compare);
  return (
    <>
      <div className="PowerMonitor__filters">
        <Input
          placeholder="Find an area"
          value={query}
          onChange={setQuery}
          fluid
        />
        {sorts.map((field) => (
          <Button
            key={field.label}
            selected={sort === field}
            onClick={() => setSort(field)}
          >
            {field.label}
          </Button>
        ))}
      </div>
      <Table className="PowerMonitor__apcs">
        <Table.Row header>
          <Table.Cell>Area</Table.Cell>
          <Table.Cell collapsing>Charge</Table.Cell>
          <Table.Cell collapsing textAlign="right">
            Draw
          </Table.Cell>
          {channels.map(([short, label]) => (
            <Tooltip key={label} content={label}>
              <Table.Cell collapsing>{short}</Table.Cell>
            </Tooltip>
          ))}
        </Table.Row>
        {areas.map(({ index, pin, charge, watts, modes }) => (
          <AreaRow
            key={index}
            pin={pin}
            charge={charge}
            watts={watts}
            modes={modes}
            locate={locate}
          />
        ))}
      </Table>
      {!areas.length && (
        <div className="PowerMonitor__empty">
          No matching APCs on this grid.
        </div>
      )}
    </>
  );
}
