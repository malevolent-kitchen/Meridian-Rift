import {
  memo,
  type Ref,
  useLayoutEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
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
  focus: Target | null;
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

type RowProps = AreaEntry &
  Pick<Props, 'locate'> & {
    selectedRef?: Ref<HTMLButtonElement>;
  };
const Charge = memo(AreaCharge);

const Channels = memo(function Channels({ modes }: { modes: number }) {
  return channels.map(([label], i) => (
    <AreaStatusCell key={label} status={(modes >> (2 * i)) & 3} />
  ));
});

// The server sends fresh arrays even for APCs whose readings have not changed.
const AreaRow = memo(function AreaRow({
  index,
  pin,
  selectedRef,
  charge,
  watts,
  modes,
  locate,
}: RowProps) {
  return (
    <tr
      className={
        selectedRef ? 'Table__row is-selected' : 'Table__row candystripe'
      }
    >
      <td className="Table__cell">
        <button
          ref={selectedRef}
          aria-current={selectedRef ? 'true' : undefined}
          className="PowerMonitor__link"
          onClick={() => locate(pinTarget(pin, index))}
        >
          <DeviceIcon kind="APC" />
          {pin[0]}
        </button>
      </td>
      <td className="Table__cell text-right text-nowrap">
        <Charge charge={charge} charging={modes & 3} />
      </td>
      <td className="Table__cell text-right text-nowrap">
        {formatPower(watts)}
      </td>
      <Channels modes={modes >> 2} />
    </tr>
  );
});

export function AreaList({ grid, readings, focus, locate }: Props) {
  const [sort, setSort] = useState(draw);
  const [query, setQuery] = useState('');
  const selected = useRef<HTMLButtonElement>(null);
  const revealed = useRef<Target | null>(null);

  // Reveal a selection once. Live readings can reorder the table while the user scrolls.
  useLayoutEffect(() => {
    if (focus?.areaIndex === undefined || revealed.current === focus) return;
    if (!selected.current) {
      setQuery('');
      return;
    }
    if (selected.current !== document.activeElement) {
      selected.current.scrollIntoView({ block: 'center' });
    }
    revealed.current = focus;
  }, [focus, query]);

  const areas = useMemo(() => {
    const rows = areaRows(grid, readings);
    const matches = query
      ? rows.filter(createSearch(query, ({ pin }) => pin[0]))
      : rows;
    return matches.sort(sort.compare);
  }, [grid, readings, query, sort]);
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
            index={index}
            selectedRef={focus?.areaIndex === index ? selected : undefined}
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
