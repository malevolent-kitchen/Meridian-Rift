// THIS IS AN APHELION UI FILE
import '../styles/interfaces/ApartmentPanel.scss';

import { type ReactNode, useMemo, useState } from 'react';
import { Box, Button, Knob, ProgressBar, Stack } from 'tgui-core/components';
import { toFixed } from 'tgui-core/math';
import { type BooleanLike, classes } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';

const KELVIN_OFFSET = 273.15;

const toCelsius = (kelvin: number) => kelvin - KELVIN_OFFSET;
const toKelvin = (celsius: number) => celsius + KELVIN_OFFSET;
const formatCelsius = (celsius: number) => `${toFixed(celsius, 1)}°C`;

/** Dimmer positions, matching GLOB.apartment_light_levels. Index 0 is "as mapped". */
const LEVEL_LABELS = ['Auto', 'Lowest', 'Low', 'Medium', 'High', 'Highest'];

const GAS_LABELS: Record<string, string> = {
  standard: 'Standard',
  nitrogen: 'Nitrogen',
  plasma: 'Plasma',
};

type Fixture = {
  key: string;
  name: string;
  x: number;
  y: number;
  on: BooleanLike;
  color: string;
  custom_color: BooleanLike;
  level: number;
  range: number;
  power: number;
  working: BooleanLike;
};

type Data = {
  authorized: BooleanLike;
  linked: BooleanLike;
  breaker_on: BooleanLike;
  lights_on: BooleanLike;
  fixtures: Fixture[];
  gas_preset: string;
  temperature: number;
  climate_active: BooleanLike;
  climate_progress: number;
  climate_pending: BooleanLike;
  seal_breaches: number;
  gas_presets: string[];
  swatches: string[];
  min_temperature: number;
  max_temperature: number;
  temperature_step: number;
  light_levels: number;
  debug_unload_available?: BooleanLike;
};

const SCREW_CORNERS = ['tl', 'tr', 'bl', 'br'];

export const ApartmentPanel = (props) => {
  const { act, data } = useBackend<Data>();
  const { authorized, debug_unload_available, linked } = data;

  return (
    <Window width={540} height={540}>
      <Window.Content>
        <div className="ApartmentPanel__faceplate">
          {SCREW_CORNERS.map((corner) => (
            <div
              key={corner}
              className={`ApartmentPanel__screw ApartmentPanel__screw--${corner}`}
            />
          ))}
          {!authorized && <Fault message="Identity not recognised" />}
          {!!authorized && !linked && <Fault message="No unit link" />}
          {!!authorized && !!linked && (
            <Stack vertical>
              <Stack.Item>
                <Stack>
                  <Stack.Item>
                    <Breaker />
                  </Stack.Item>
                  <Stack.Item grow>
                    <LightingReadout />
                  </Stack.Item>
                </Stack>
              </Stack.Item>
              <Stack.Item>
                <ClimateReadout />
              </Stack.Item>
              {!!debug_unload_available && (
                <Stack.Item>
                  {/* Temporary regression control: remove after Task 9's legacy
                      and district lifecycle evidence is accepted. */}
                  <Button.Confirm
                    color="danger"
                    icon="person-through-window"
                    width="100%"
                    confirmContent="Save and deload this apartment now?"
                    onClick={() => act('debug_unload')}
                  >
                    Unload Apartment (Debug)
                  </Button.Confirm>
                </Stack.Item>
              )}
            </Stack>
          )}
        </div>
      </Window.Content>
    </Window>
  );
};

function Fault(props: { message: string }) {
  return (
    <Readout label="Status">
      <div className="ApartmentPanel__fault">{props.message}</div>
    </Readout>
  );
}

type ReadoutProps = {
  label: string;
  header?: ReactNode;
  fill?: boolean;
  children: ReactNode;
};

/** One engraved-and-labelled LCD module on the faceplate. */
function Readout(props: ReadoutProps) {
  const { label, header, fill, children } = props;

  return (
    <div
      className={classes([
        'ApartmentPanel__module',
        fill && 'ApartmentPanel__module--fill',
      ])}
    >
      <div className="ApartmentPanel__moduleHeader">
        <span className="ApartmentPanel__engraved">{label}</span>
        {header}
      </div>
      <div className="ApartmentPanel__lcd">{children}</div>
    </div>
  );
}

function Breaker() {
  const { act, data } = useBackend<Data>();
  const { breaker_on } = data;

  return (
    <div className="ApartmentPanel__breaker">
      <div className="ApartmentPanel__engraved">Mains</div>
      <div
        className={classes([
          'ApartmentPanel__lamp',
          breaker_on && 'ApartmentPanel__lamp--live',
        ])}
      />
      <Button
        className={classes([
          'ApartmentPanel__lever',
          breaker_on && 'ApartmentPanel__lever--closed',
        ])}
        tooltip={breaker_on ? 'Cut power to the unit' : 'Restore unit power'}
        onClick={() => act('toggle_breaker')}
      >
        <span className="ApartmentPanel__leverHandle" />
      </Button>
      <div className="ApartmentPanel__breakerState">
        {breaker_on ? 'CLOSED' : 'OPEN'}
      </div>
    </div>
  );
}

function LightingReadout() {
  const { act, data } = useBackend<Data>();
  const { fixtures = [], lights_on, breaker_on } = data;

  const [ticked, setTicked] = useState<string[]>([]);
  const [expanded, setExpanded] = useState<string | null>(null);

  const liveKeys = useMemo(
    () => new Set(fixtures.map((fixture) => fixture.key)),
    [fixtures],
  );
  // Fixtures can go away under us - a resync, or one pulled off the wall - so
  // the selection is filtered against what is actually there rather than trusted.
  const selection = useMemo(
    () => ticked.filter((key) => liveKeys.has(key)),
    [ticked, liveKeys],
  );

  function toggleTick(key: string) {
    setTicked((current) =>
      current.includes(key)
        ? current.filter((other) => other !== key)
        : [...current, key],
    );
  }

  return (
    <Readout
      label="Lighting"
      header={
        <span>
          <Button
            className="ApartmentPanel__chip"
            disabled={!breaker_on}
            selected={!!lights_on}
            tooltip="Master switch for the whole unit"
            onClick={() => act('toggle_lights')}
          >
            {lights_on ? 'ROOM ON' : 'ROOM OFF'}
          </Button>
          <Button
            className="ApartmentPanel__chip"
            icon="rotate"
            tooltip="Re-scan the unit for fixtures"
            onClick={() => act('resync')}
          />
        </span>
      }
    >
      <div className="ApartmentPanel__scroll">
        {fixtures.length === 0 ? (
          <div className="ApartmentPanel__empty">No fixtures detected.</div>
        ) : (
          fixtures.map((fixture) => (
            <FixtureRow
              key={fixture.key}
              fixture={fixture}
              ticked={selection.includes(fixture.key)}
              expanded={expanded === fixture.key}
              onTick={() => toggleTick(fixture.key)}
              onExpand={() =>
                setExpanded((current) =>
                  current === fixture.key ? null : fixture.key,
                )
              }
            />
          ))
        )}
      </div>
      <BulkBar
        selection={selection}
        onSelectAll={() => setTicked(fixtures.map((fixture) => fixture.key))}
        onSelectNone={() => setTicked([])}
      />
    </Readout>
  );
}

type FixtureRowProps = {
  fixture: Fixture;
  ticked: boolean;
  expanded: boolean;
  onTick: () => void;
  onExpand: () => void;
};

function FixtureRow(props: FixtureRowProps) {
  const { data } = useBackend<Data>();
  const { swatches = [] } = data;
  const { fixture, ticked, expanded, onTick, onExpand } = props;

  const keys = [fixture.key];

  return (
    <div
      className={classes([
        'ApartmentPanel__row',
        ticked && 'ApartmentPanel__row--ticked',
      ])}
    >
      <Stack align="center">
        <Stack.Item>
          <Button.Checkbox
            checked={ticked}
            className="ApartmentPanel__tick"
            onClick={onTick}
          />
        </Stack.Item>
        <Stack.Item grow>
          <Button
            className="ApartmentPanel__disclosure"
            icon={expanded ? 'caret-down' : 'caret-right'}
            onClick={onExpand}
          >
            {fixture.name}
          </Button>
          <span className="ApartmentPanel__coords">
            {fixture.x},{fixture.y}
          </span>
        </Stack.Item>
        <Stack.Item>
          <Box
            className="ApartmentPanel__swatch"
            style={{ background: fixture.color }}
          />
        </Stack.Item>
        <Stack.Item>
          {fixture.working ? (
            <FixtureOnOff keys={keys} on={!!fixture.on} />
          ) : (
            <span className="ApartmentPanel__fault">FAULT</span>
          )}
        </Stack.Item>
      </Stack>
      {expanded && (
        <div className="ApartmentPanel__rowDetail">
          <Stack align="center">
            <Stack.Item className="ApartmentPanel__detailLabel">
              Brightness
            </Stack.Item>
            <Stack.Item grow>
              <Dimmer keys={keys} level={fixture.level} />
            </Stack.Item>
            <Stack.Item className="ApartmentPanel__reading">
              {`⌀${toFixed(fixture.range, 1)} · ×${toFixed(fixture.power, 2)}`}
            </Stack.Item>
          </Stack>
          <Stack align="center" mt={0.5}>
            <Stack.Item className="ApartmentPanel__detailLabel">
              Colour
            </Stack.Item>
            <Stack.Item grow>
              <SwatchRow
                keys={keys}
                current={fixture.color}
                swatches={swatches}
                canReset={!!fixture.custom_color}
              />
            </Stack.Item>
          </Stack>
        </div>
      )}
    </div>
  );
}

type DimmerProps = {
  keys: string[];
  /** The position to show as active, or 0 for "as mapped". Pass -1 when a
   *  selection holds a mix of positions and none should read as active. */
  level: number;
};

/** A stepped dimmer. Every position is one click at a known value, so nothing here
 *  round-trips a dragged number that could come back changed. */
function Dimmer(props: DimmerProps) {
  const { act, data } = useBackend<Data>();
  const { light_levels } = data;
  const { keys, level } = props;

  const positions = Array.from({ length: light_levels + 1 }, (_, index) => index);

  return (
    <span className="ApartmentPanel__dimmer">
      {positions.map((position) => (
        <Button
          key={position}
          className={classes([
            'ApartmentPanel__notch',
            position === 0 && 'ApartmentPanel__notch--auto',
            position === level && 'ApartmentPanel__notch--active',
          ])}
          tooltip={LEVEL_LABELS[position]}
          onClick={() =>
            act('set_fixtures', { keys, set_level: 1, level: position })
          }
        >
          {position === 0 ? 'A' : position}
        </Button>
      ))}
    </span>
  );
}

function FixtureOnOff(props: { keys: string[]; on: boolean }) {
  const { act } = useBackend<Data>();
  const { keys, on } = props;

  return (
    <Button
      className="ApartmentPanel__chip"
      selected={on}
      onClick={() => act('set_fixtures', { keys, set_on: 1, on: on ? 0 : 1 })}
    >
      {on ? 'ON' : 'OFF'}
    </Button>
  );
}

type SwatchRowProps = {
  keys: string[];
  current: string;
  swatches: string[];
  canReset: boolean;
};

function SwatchRow(props: SwatchRowProps) {
  const { act } = useBackend<Data>();
  const { keys, current, swatches, canReset } = props;

  return (
    <span className="ApartmentPanel__swatchRow">
      {swatches.map((swatch) => (
        <Button
          key={swatch}
          className={classes([
            'ApartmentPanel__swatch',
            'ApartmentPanel__swatch--button',
            swatch.toLowerCase() === current?.toLowerCase() &&
              'ApartmentPanel__swatch--active',
          ])}
          style={{ background: swatch }}
          tooltip={swatch}
          onClick={() =>
            act('set_fixtures', { keys, set_color: 1, color: swatch })
          }
        />
      ))}
      <Button
        className="ApartmentPanel__chip"
        icon="eye-dropper"
        tooltip="Pick a custom colour"
        onClick={() => act('pick_color', { keys, color: current })}
      />
      <Button
        className="ApartmentPanel__chip"
        disabled={!canReset}
        tooltip="Back to the fixture's own colour"
        onClick={() => act('set_fixtures', { keys, set_color: 1, color: '' })}
      >
        RESET
      </Button>
    </span>
  );
}

type BulkBarProps = {
  selection: string[];
  onSelectAll: () => void;
  onSelectNone: () => void;
};

function BulkBar(props: BulkBarProps) {
  const { act, data } = useBackend<Data>();
  const { fixtures = [], swatches = [] } = data;
  const { selection, onSelectAll, onSelectNone } = props;

  const none = selection.length === 0;
  // Only read as a position when everything ticked already agrees on one.
  const levels = new Set(
    fixtures
      .filter((fixture) => selection.includes(fixture.key))
      .map((fixture) => fixture.level),
  );
  const sharedLevel = levels.size === 1 ? [...levels][0] : -1;

  return (
    <div className="ApartmentPanel__bulk">
      <Stack align="center">
        <Stack.Item>
          <Button className="ApartmentPanel__chip" onClick={onSelectAll}>
            ALL
          </Button>
          <Button className="ApartmentPanel__chip" onClick={onSelectNone}>
            NONE
          </Button>
        </Stack.Item>
        <Stack.Item grow className="ApartmentPanel__detailLabel">
          {none ? 'no selection' : `${selection.length} selected`}
        </Stack.Item>
        <Stack.Item>
          <Button
            className="ApartmentPanel__chip"
            disabled={none}
            onClick={() =>
              act('set_fixtures', { keys: selection, set_on: 1, on: 1 })
            }
          >
            ON
          </Button>
          <Button
            className="ApartmentPanel__chip"
            disabled={none}
            onClick={() =>
              act('set_fixtures', { keys: selection, set_on: 1, on: 0 })
            }
          >
            OFF
          </Button>
        </Stack.Item>
      </Stack>
      {!none && (
        <>
          <Stack align="center" mt={0.5}>
            <Stack.Item className="ApartmentPanel__detailLabel">
              Brightness
            </Stack.Item>
            <Stack.Item grow>
              <Dimmer keys={selection} level={sharedLevel} />
            </Stack.Item>
          </Stack>
          <Stack align="center" mt={0.5}>
            <Stack.Item className="ApartmentPanel__detailLabel">
              Colour
            </Stack.Item>
            <Stack.Item grow>
              <SwatchRow
                keys={selection}
                current=""
                swatches={swatches}
                canReset
              />
            </Stack.Item>
          </Stack>
        </>
      )}
    </div>
  );
}

function ClimateReadout() {
  const { act, data } = useBackend<Data>();
  const {
    breaker_on,
    climate_active,
    climate_pending,
    climate_progress,
    gas_preset,
    seal_breaches,
    gas_presets = [],
    max_temperature,
    min_temperature,
    temperature,
    temperature_step,
  } = data;

  const celsius = toCelsius(temperature);
  const minCelsius = toCelsius(min_temperature);
  const maxCelsius = toCelsius(max_temperature);
  const atLimit = celsius <= minCelsius || celsius >= maxCelsius;

  return (
    <Readout
      label="Climate"
      header={
        <span>
          {seal_breaches > 0 && (
            <span className="ApartmentPanel__limitLamp ApartmentPanel__limitLamp--lit">
              {`NOT AIRTIGHT · ${seal_breaches} OPEN`}
            </span>
          )}
          <span
            className={classes([
              'ApartmentPanel__limitLamp',
              atLimit && 'ApartmentPanel__limitLamp--lit',
            ])}
          >
            SAFETY LIMIT
          </span>
        </span>
      }
    >
      <Stack align="center">
        <Stack.Item>
          <Knob
            animated
            size={1.9}
            value={celsius}
            unit="°C"
            minValue={minCelsius}
            maxValue={maxCelsius}
            step={temperature_step}
            stepPixelSize={3}
            format={formatCelsius}
            ranges={{
              blue: [minCelsius, 18],
              good: [18, 26],
              bad: [26, maxCelsius],
            }}
            onChange={(event, value) =>
              act('set_temperature', { temperature: toKelvin(value) })
            }
          />
        </Stack.Item>
        <Stack.Item grow>
          <div className="ApartmentPanel__detailLabel">Air Handler</div>
          <div className="ApartmentPanel__mixRow">
            {gas_presets.map((preset) => (
              <Button
                key={preset}
                className="ApartmentPanel__mixButton"
                selected={preset === gas_preset}
                onClick={() => act('set_gas', { preset })}
              >
                {GAS_LABELS[preset] ?? preset}
              </Button>
            ))}
          </div>
          {climate_active ? (
            <ProgressBar
              className="ApartmentPanel__cycle"
              value={climate_progress}
              minValue={0}
              maxValue={1}
            >
              CYCLING {Math.round(climate_progress * 100)}%
            </ProgressBar>
          ) : (
            <Button
              className="ApartmentPanel__commit"
              disabled={!breaker_on}
              selected={!!climate_pending}
              tooltip={
                breaker_on
                  ? 'Purge the unit and refill it to these settings'
                  : 'The air handler needs mains power'
              }
              onClick={() => act('commit_climate')}
            >
              {climate_pending ? 'RUN CYCLE *' : 'RUN CYCLE'}
            </Button>
          )}
        </Stack.Item>
      </Stack>
    </Readout>
  );
}
