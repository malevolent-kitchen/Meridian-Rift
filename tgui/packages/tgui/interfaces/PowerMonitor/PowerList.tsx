import { Fragment, type ReactNode, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { formatPower } from 'tgui-core/format';
import { pluralize } from 'tgui-core/string';
import {
  areaRows,
  bankTarget,
  byDraw,
  type MonitorData,
  type Network,
  pinTarget,
  type SelectGrid,
  shortName,
  type Target,
} from './model';
import { DeviceIcon, FlowArrow } from './PowerIcons';

type Props = {
  network: Network;
  grid: Network['main'];
  live: MonitorData['powerReadings'];
  select: SelectGrid;
  locate: (target: Target) => void;
};

function Battery({ charge }: { charge: number }) {
  const fill =
    charge < 20
      ? '#cb1600'
      : charge < 50
        ? '#db8e10'
        : charge < 75
          ? '#658400'
          : '#008900';
  return (
    <span className="PowerMonitor__battery" title="Stored charge">
      <span style={{ width: `${charge}%`, backgroundColor: fill }} />
      <strong>{charge}%</strong>
    </span>
  );
}

function Watts({ value }: { value: number }) {
  return <span className="PowerMonitor__watts">{formatPower(value)}</span>;
}

function Caret({ open }: { open: boolean }) {
  return <Icon name={open ? 'caret-down' : 'caret-right'} width="12px" />;
}

type GroupProps<T> = {
  label: string;
  items: T[];
  children: (item: T) => ReactNode;
};

function FeedGroup<T>({ label, items, children }: GroupProps<T>) {
  const [open, setOpen] = useState(false);
  if (!items.length) return null;
  return (
    <>
      <button
        className="PowerMonitor__group"
        aria-expanded={open}
        onClick={() => setOpen(!open)}
      >
        <Caret open={open} />
        {label} ({items.length})
      </button>
      {open && items.map(children)}
    </>
  );
}

type BranchProps = Omit<Props, 'locate'> & {
  showAreas: () => void;
};

type SubnetworkProps = BranchProps & {
  expanded: boolean;
  toggle: () => void;
};

export function Subnetworks(props: SubnetworkProps) {
  const { grid, network, live, select, expanded, toggle } = props;
  return (
    <>
      {network.branches.map((branch) => {
        const { id, areas, feeding, name, index } = branch;
        const chosen = grid === branch;
        const main = branch === network.main;
        const local = id === network.local;
        const description = `${areas.length} ${pluralize('APC', areas.length)} · ${feeding.length} SMES`;
        const open = chosen && expanded;
        return (
          <Fragment key={id}>
            <button
              className="PowerMonitor__row"
              aria-pressed={chosen}
              aria-expanded={open}
              title={description}
              onClick={
                chosen
                  ? toggle
                  : () => select(id, main ? undefined : bankTarget(feeding[0]))
              }
            >
              <DeviceIcon kind="Substation" />
              <div className="PowerMonitor__name">
                <strong>{name}</strong>
                {main && (
                  <small>
                    {description}
                    {local && ' · This console'}
                  </small>
                )}
                {!main && local && <small>This console</small>}
              </div>
              {!main && feeding.length === 1 && (
                <Battery charge={live.banks[feeding[0].index][0]} />
              )}
              <Watts value={live.grids[index].power[1]} />
            </button>
            {open && <BranchLinks {...props} />}
          </Fragment>
        );
      })}
      <FeedGroup label="Generation feeds" items={network.feeds}>
        {(feed) => {
          const source = feed.sources[0];
          const target = source
            ? pinTarget(source)
            : feed.drawing[0] && bankTarget(feed.drawing[0]);
          return (
            <button
              key={feed.id}
              className="PowerMonitor__feed"
              aria-pressed={grid.id === feed.id}
              title={feed.name}
              onClick={() => select(feed.id, target, 'Sources')}
            >
              <DeviceIcon kind="Source" source={source} feedName={feed.name} />
              <span className="PowerMonitor__name">
                {feed.name.replace(/ (Maintenance )?feed$/, '')}
                {feed.id === network.local && ' · This console'}
              </span>
              <Watts value={live.grids[feed.index].power[0]} />
            </button>
          );
        }}
      </FeedGroup>
    </>
  );
}

function BranchLinks({ grid, network, live, select, showAreas }: BranchProps) {
  const { id, feeding, areas, index } = grid;
  const main = grid === network.main;
  return (
    <div className="PowerMonitor__links">
      {feeding.map((bank) => {
        const [charge, input, output] = live.banks[bank.index];
        const supply = network.getGrid(bank.input);
        return (
          <button
            key={bank.index}
            title={`${bank.name} · ${bank.x}, ${bank.y}`}
            disabled={!supply}
            onClick={() =>
              supply && select(supply.id, bankTarget(bank), 'Sources')
            }
          >
            <FlowArrow supply />
            <DeviceIcon kind="SMES" />
            <span className="PowerMonitor__name">
              {main
                ? shortName(bank.name)
                : supply
                  ? `From ${supply.name}`
                  : 'Disconnected input'}
            </span>
            <Battery charge={charge} />
            <Watts value={main ? output : input} />
          </button>
        );
      })}
      {areaRows(grid, live.grids[index])
        .sort(byDraw)
        .slice(0, 4)
        .map(({ pin, index, charge, watts }) => (
          <button
            key={index}
            title={`${pin[0]} APC`}
            onClick={() => select(id, pinTarget(pin), 'APCs')}
          >
            <FlowArrow />
            <DeviceIcon kind="APC" />
            <span className="PowerMonitor__name">{shortName(pin[0])} APC</span>
            <Battery charge={charge} />
            <Watts value={watts} />
          </button>
        ))}
      {areas.length > 4 && (
        <button onClick={showAreas}>
          <FlowArrow /> All {areas.length} APCs
        </button>
      )}
    </div>
  );
}

type UnitProps = {
  monitor: Props;
  bank: Network['banks'][number];
  supply: boolean;
};

function StorageUnit({ monitor, bank, supply }: UnitProps) {
  const { grid, network, live, select, locate } = monitor;
  const [open, setOpen] = useState(false);
  const [charge, input, output] = live.banks[bank.index];
  const linked = network.getGrid(supply ? bank.input : bank.output);
  const showLink = linked !== grid;
  return (
    <div className="PowerMonitor__unit">
      <button
        className="PowerMonitor__row"
        aria-expanded={showLink ? open : undefined}
        onClick={() => {
          if (!open) locate(bankTarget(bank));
          if (showLink) setOpen(!open);
        }}
      >
        <DeviceIcon kind="SMES" />
        <div className="PowerMonitor__name">
          <strong>{bank.name}</strong>
          <small>
            {bank.x}, {bank.y} · In {formatPower(input)} · Out{' '}
            {formatPower(output)}
          </small>
        </div>
        <Battery charge={charge} />
        {showLink && <Caret open={open} />}
      </button>
      {open && showLink && (
        <div className="PowerMonitor__links">
          <button
            disabled={!linked}
            onClick={() =>
              linked &&
              select(
                linked.id,
                bankTarget(bank),
                supply ? 'Sources' : 'Subnetworks',
              )
            }
          >
            <FlowArrow supply={supply} />
            <DeviceIcon
              kind={linked && !linked.branch ? 'Source' : 'Substation'}
              source={linked?.sources[0]}
              feedName={linked?.name}
            />
            <span className="PowerMonitor__name">
              {supply ? 'From ' : 'Feeds '}
              {linked?.name ?? 'disconnected'}
            </span>
            <Watts value={supply ? input : output} />
          </button>
        </div>
      )}
    </div>
  );
}

export function Storage(props: Props) {
  const { feeding, drawing } = props.grid;
  if (!feeding.length && !drawing.length) {
    return <div className="PowerMonitor__empty">No storage connected.</div>;
  }
  return (
    <>
      {feeding.length > 0 && (
        <div className="PowerMonitor__subtitle">Feeding this grid</div>
      )}
      {feeding.map((bank) => (
        <StorageUnit key={bank.index} monitor={props} bank={bank} supply />
      ))}
      {drawing.length > 0 && (
        <div className="PowerMonitor__subtitle">Drawing from this grid</div>
      )}
      {drawing.map((bank) => (
        <StorageUnit
          key={bank.index}
          monitor={props}
          bank={bank}
          supply={false}
        />
      ))}
    </>
  );
}

export function Sources({ grid, network, live, select, locate }: Props) {
  const { sources, feeding, index } = grid;
  return (
    <>
      {!!sources.length && (
        <div className="PowerMonitor__subtitle">Generators</div>
      )}
      {sources.map((pin, i) => (
        <button
          key={i}
          className="PowerMonitor__row"
          onClick={() => locate(pinTarget(pin))}
        >
          <DeviceIcon kind="Source" source={pin} />
          <div className="PowerMonitor__name">
            <strong>{pin[0]}</strong>
            <small>
              {pin[4]} · {pin[1]}, {pin[2]}
            </small>
          </div>
          <Watts value={live.grids[index].generation[i]} />
        </button>
      ))}
      <FeedGroup label="Incoming SMES" items={feeding}>
        {(bank) => {
          const [charge, , output] = live.banks[bank.index];
          const supply = network.getGrid(bank.input);
          return (
            <button
              key={bank.index}
              className="PowerMonitor__row"
              onClick={() =>
                supply
                  ? select(supply.id, bankTarget(bank), 'Sources')
                  : locate(bankTarget(bank))
              }
            >
              <DeviceIcon kind="SMES" />
              <div className="PowerMonitor__name">
                <strong>{bank.name}</strong>
                <small>
                  {supply?.name ?? 'Disconnected input'} · {bank.x}, {bank.y}
                </small>
              </div>
              <Battery charge={charge} />
              <Watts value={output} />
            </button>
          );
        }}
      </FeedGroup>
      {!sources.length && !feeding.length && (
        <div className="PowerMonitor__empty">No sources on this grid.</div>
      )}
    </>
  );
}
