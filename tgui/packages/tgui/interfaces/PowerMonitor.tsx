// APHELION EDIT ADDITION START - POWER_MONITOR
import { useCallback, useMemo, useState } from 'react';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import { LoadingScreen } from './common/LoadingScreen';
import { AreaList } from './PowerMonitor/AreaList';
import {
  connections,
  type MonitorData,
  type SelectGrid,
  type Tab,
  type Target,
  tabs,
} from './PowerMonitor/model';
import { MapToggle } from './PowerMonitor/PowerIcons';
import { Sources, Storage, Subnetworks } from './PowerMonitor/PowerList';
import { PowerMap } from './PowerMonitor/PowerMap';
import { PowerTrend } from './PowerMonitor/PowerTrend';
import { circuits } from './PowerMonitor/Wireframe';

export { AreaCharge, powerRank } from './PowerMonitor/Area';

export const monitorSize = { width: 1120, height: 778 };

export function PowerMonitor() {
  return (
    <Window {...monitorSize}>
      <Window.Content>
        <PowerMonitorContent />
      </Window.Content>
    </Window>
  );
}

export function PowerMonitorContent() {
  const { data } = useBackend<MonitorData>();
  const { powerLayout, powerReadings } = data;
  if (
    !powerLayout ||
    !powerReadings ||
    powerLayout.version !== powerReadings.version
  ) {
    return <LoadingScreen />;
  }
  if (!powerLayout.grids.length) {
    return (
      <div className="PowerMonitor__empty">No power network connected.</div>
    );
  }
  return (
    <Monitor
      key={powerLayout.version}
      powerLayout={powerLayout}
      powerReadings={powerReadings}
      powerDecks={data.powerDecks ?? []}
    />
  );
}

function Monitor({
  powerLayout: layout,
  powerReadings: live,
  powerDecks,
}: MonitorData) {
  const network = useMemo(() => connections(layout), [layout]);
  const main = network.main.id;
  const [visible, setVisible] = useState(() => circuits.map(() => true));
  const [expanded, setExpanded] = useState(false);
  const [selection, setSelection] = useState<number>();
  const selected = selection ?? main;
  const [focus, setFocus] = useState<Target | null>(null);
  const [tab, setTab] = useState<Tab>('Subnetworks');
  const grid = network.getGrid(selected) ?? network.main;
  const select = useCallback<SelectGrid>(
    (id, target, next = 'Subnetworks') => {
      setExpanded(false);
      if (id !== selected) setSelection(id);
      setFocus(target ?? null);
      setTab(next);
    },
    [selected],
  );
  const list = { grid, network, live, select, locate: setFocus };

  return (
    <div className="PowerMonitor">
      {selection !== undefined && (
        <div
          key={selection}
          className="PowerMonitor__signal"
          aria-hidden="true"
        />
      )}
      <PowerMap
        visible={visible}
        network={network}
        decks={powerDecks}
        grid={grid}
        tab={tab}
        focus={focus}
        select={select}
      />
      <div className="PowerMonitor__details">
        <div className="PowerMonitor__head">
          <div className="PowerMonitor__title">
            <strong>{grid.name}</strong>
            {selected !== main && (
              <button onClick={() => select(main)}>← Main grid</button>
            )}
          </div>
          <PowerTrend
            layout={layout}
            readings={live.grids}
            index={grid.index}
          />
        </div>
        <div className="PowerMonitor__tabs">
          {tabs.map((name) => (
            <button
              key={name}
              aria-pressed={tab === name}
              onClick={() => setTab(name)}
            >
              {name}
            </button>
          ))}
        </div>
        <div
          className="PowerMonitor__list"
          key={tab === 'Subnetworks' ? tab : tab + selected}
        >
          {tab === 'Subnetworks' && (
            <Subnetworks
              {...list}
              expanded={expanded}
              toggle={() => setExpanded(!expanded)}
              showAreas={() => setTab('APCs')}
            />
          )}
          {tab === 'SMES' && <Storage {...list} />}
          {tab === 'APCs' && (
            <AreaList
              grid={grid}
              readings={live.grids[grid.index]}
              focus={focus}
              locate={setFocus}
            />
          )}
          {tab === 'Sources' && <Sources {...list} />}
        </div>
        <div className="PowerMap__circuits">
          <div>Toggle cable networks</div>
          <div>
            {circuits.map((circuit, index) => (
              <MapToggle
                key={circuit.label}
                {...circuit}
                checked={visible[index]}
                onClick={() =>
                  setVisible(visible.map((on, i) => (index === i ? !on : on)))
                }
              />
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
// APHELION EDIT ADDITION END - POWER_MONITOR
/* // APHELION EDIT REMOVAL START - POWER_MONITOR - The shared console and NTOS view use the same grid data.
import { useState } from 'react';
import {
  Box,
  Button,
  Chart,
  ColorBox,
  Flex,
  Icon,
  LabeledList,
  ProgressBar,
  Section,
  Stack,
  Table,
  Tooltip,
} from 'tgui-core/components';
import { toFixed } from 'tgui-core/math';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { LoadingScreen } from './common/LoadingScreen';

type Data = {
  areas: Area[];
  history: PowerHistory;
};

type Area = {
  charge: number;
  charging: number;
  env: number;
  eqp: number;
  lgt: number;
  load: string;
  name: string;
};

type PowerHistory = {
  demand: number[];
  supply: number[];
};

export function powerRank(str: string): number {
  const unit = String(str.split(' ')[1]).toLowerCase();
  return ['w', 'kw', 'mw', 'gw'].indexOf(unit);
}

// Oh no not another sorting algorithm
function powerSort(a: Area, b: Area): number {
  const sortedByRank = powerRank(a.load) - powerRank(b.load);
  const sortedByLoad = parseFloat(a.load) - parseFloat(b.load);

  if (sortedByRank !== 0) {
    return sortedByRank;
  }
  return sortedByLoad;
}

function nameSort(a: Area, b: Area): number {
  if (a.name < b.name) {
    return -1;
  }
  if (a.name > b.name) {
    return 1;
  }
  return 0;
}

export function PowerMonitor() {
  return (
    <Window width={550} height={700}>
      <Window.Content>
        <PowerMonitorContent />
      </Window.Content>
    </Window>
  );
}

const PEAK_DRAW = 500000;

export function PowerMonitorContent(props) {
  const { data } = useBackend<Data>();
  const { history } = data;

  if (!history) {
    return 'Loading...';
  }

  const supply = history.supply[history.supply.length - 1] || 0;
  const demand = history.demand[history.demand.length - 1] || 0;

  const supplyData = history.supply.map((value, i) => [i, value]);
  const demandData = history.demand.map((value, i) => [i, value]);

  const maxValue = Math.max(PEAK_DRAW, ...history.supply, ...history.demand);

  if (supplyData.length === 0 || demandData.length === 0) {
    return <LoadingScreen />;
  }

  return (
    <Stack fill vertical>
      <Stack.Item>
        <Flex mx={-0.5}>
          <Flex.Item mx={0.5} width="200px">
            <Section>
              <LabeledList>
                <LabeledList.Item label="Supply">
                  <ProgressBar
                    value={supply}
                    minValue={0}
                    maxValue={maxValue}
                    color="teal"
                  >
                    {`${toFixed(supply / 1000)} kW`}
                  </ProgressBar>
                </LabeledList.Item>
                <LabeledList.Item label="Draw">
                  <ProgressBar
                    value={demand}
                    minValue={0}
                    maxValue={maxValue}
                    color="pink"
                  >
                    {`${toFixed(demand / 1000)} kW`}
                  </ProgressBar>
                </LabeledList.Item>
              </LabeledList>
            </Section>
          </Flex.Item>
          <Flex.Item mx={0.5} grow>
            <Section position="relative" fill>
              <Chart.Line
                fillPositionedParent
                data={supplyData}
                rangeX={[0, supplyData.length - 1]}
                rangeY={[0, maxValue]}
                strokeColor="rgba(0, 181, 173, 1)"
                fillColor="rgba(0, 181, 173, 0.25)"
              />
              <Chart.Line
                fillPositionedParent
                data={demandData}
                rangeX={[0, demandData.length - 1]}
                rangeY={[0, maxValue]}
                strokeColor="rgba(224, 57, 151, 1)"
                fillColor="rgba(224, 57, 151, 0.25)"
              />
            </Section>
          </Flex.Item>
        </Flex>
      </Stack.Item>
      <Stack.Item grow>
        <StationAreas />
      </Stack.Item>
    </Stack>
  );
}

function StationAreas(props) {
  const { data } = useBackend<Data>();

  const [sortByField, setSortByField] = useState('');

  const areas = data.areas
    .map((area, i) => ({
      ...area,
      // Generate a unique id
      id: area.name + i,
    }))
    .sort((a, b) => {
      if (sortByField === 'name') {
        return nameSort(a, b);
      }
      if (sortByField === 'charge') {
        return a.charge - b.charge;
      }
      if (sortByField === 'draw') {
        return powerSort(b, a);
      }
      return 0;
    });

  return (
    <Stack fill vertical>
      <Section height={3}>
        <Box>
          <Box inline mr={2} color="label">
            Sort by:
          </Box>
          <Button.Checkbox
            checked={sortByField === 'name'}
            onClick={() => setSortByField(sortByField !== 'name' ? 'name' : '')}
          >
            Name
          </Button.Checkbox>
          <Button.Checkbox
            checked={sortByField === 'charge'}
            onClick={() =>
              setSortByField(sortByField !== 'charge' ? 'charge' : '')
            }
          >
            Charge
          </Button.Checkbox>
          <Button.Checkbox
            checked={sortByField === 'draw'}
            onClick={() => setSortByField(sortByField !== 'draw' ? 'draw' : '')}
          >
            Draw
          </Button.Checkbox>
        </Box>
      </Section>

      <Stack.Item grow mt={-1}>
        <Section fill scrollable>
          <Table>
            <Table.Row header>
              <Table.Cell>Area</Table.Cell>
              <Table.Cell collapsing>Charge</Table.Cell>
              <Table.Cell textAlign="right" width={7}>
                Draw
              </Table.Cell>
              <Tooltip content="Equipment power">
                <Table.Cell collapsing>Eqp</Table.Cell>
              </Tooltip>
              <Tooltip content="Lighting power">
                <Table.Cell collapsing>Lgt</Table.Cell>
              </Tooltip>
              <Tooltip content="Environment power">
                <Table.Cell collapsing>Env</Table.Cell>
              </Tooltip>
            </Table.Row>
            {areas.map((area) => (
              <tr key={area.id} className="Table__row candystripe">
                <td>{area.name}</td>
                <td className="Table__cell text-right text-nowrap">
                  <AreaCharge charging={area.charging} charge={area.charge} />
                </td>
                <td className="Table__cell text-right text-nowrap">
                  {area.load}
                </td>
                <td className="Table__cell text-center text-nowrap">
                  <AreaStatusColorBox status={area.eqp} />
                </td>
                <td className="Table__cell text-center text-nowrap">
                  <AreaStatusColorBox status={area.lgt} />
                </td>
                <td className="Table__cell text-center text-nowrap">
                  <AreaStatusColorBox status={area.env} />
                </td>
              </tr>
            ))}
          </Table>
        </Section>
      </Stack.Item>
    </Stack>
  );
}

type AreaChargeProps = {
  charge: number;
  charging: number;
};

const NOT_CHARGING = 0;
const CHARGING = 1;
const CHARGED = 2;

export function AreaCharge(props: AreaChargeProps) {
  const { charging, charge } = props;

  let name: string;
  if (charging === NOT_CHARGING) {
    name = charge > 50 ? 'battery-half' : 'battery-quarter';
  } else if (charging === CHARGING) {
    name = 'bolt';
  } else {
    name = 'battery-full';
  }

  return (
    <>
      <Icon
        width="18px"
        textAlign="center"
        name={name}
        color={
          (charging === NOT_CHARGING && (charge > 50 ? 'yellow' : 'red')) ||
          (charging === CHARGING && 'yellow') ||
          (charging === CHARGED && 'green')
        }
      />
      <Box inline width="36px" textAlign="right">
        {`${toFixed(charge)}%`}
      </Box>
    </>
  );
}

type AreaStatusColorBoxProps = {
  status: number;
};

function AreaStatusColorBox(props: AreaStatusColorBoxProps) {
  const { status } = props;

  const power = Boolean(status & 2);
  const mode = Boolean(status & 1);
  const tooltipText = `${power ? 'On' : 'Off'} [${mode ? 'auto' : 'manual'}]`;

  return (
    <Tooltip content={tooltipText}>
      <ColorBox
        color={power ? 'good' : 'bad'}
        content={mode ? undefined : 'M'}
      />
    </Tooltip>
  );
}
*/ // APHELION EDIT REMOVAL END - POWER_MONITOR
