import { memo, useState } from 'react';
import { Chart, ProgressBar } from 'tgui-core/components';
import { formatPower } from 'tgui-core/format';
import { clamp01 } from 'tgui-core/math';
import type { Layout, Readings, Sample } from './model';

const series = [
  { label: 'Supply', color: 'teal', rgb: '0,181,173' },
  { label: 'Draw', color: 'pink', rgb: '224,57,151' },
];
const historyLength = 60;

type Props = { layout: Layout; readings: Readings[]; index: number };

export function PowerTrend({ layout, readings, index }: Props) {
  // The initial packet has the last 60 points. Live packets carry only the latest one.
  const [history, setHistory] = useState(() =>
    layout.grids.map((grid, i) => ({
      time: readings[i].sample,
      samples: grid.history,
    })),
  );
  if (readings.some((reading, i) => reading.sample !== history[i].time)) {
    setHistory(
      history.map((previous, i) => {
        const { sample, samplePower } = readings[i];
        if (sample === previous.time) return previous;
        return {
          time: sample,
          samples: samplePower
            ? previous.samples.slice(1 - historyLength).concat([samplePower])
            : [],
        };
      }),
    );
    return null;
  }
  const { power } = readings[index];
  const samples = history[index].samples;
  const peak = samples.reduce(
    (max, sample) => Math.max(max, sample[0], sample[1]),
    Math.max(1, power[0], power[1]),
  );
  return (
    <div className="PowerTrend">
      <div className="PowerTrend__values">
        {series.map(({ label, color }, i) => (
          <div key={label}>
            <span>{label}</span>
            <ProgressBar value={power[i]} maxValue={peak} color={color}>
              {formatPower(power[i])}
            </ProgressBar>
          </div>
        ))}
      </div>
      <Graph samples={samples.length ? samples : [power]} peak={peak} />
    </div>
  );
}

const Graph = memo(function Graph({
  samples,
  peak,
}: {
  samples: Sample[];
  peak: number;
}) {
  return (
    <div className="PowerTrend__chart">
      {series.map(({ rgb }, i) => (
        <Chart.Line
          key={rgb}
          fillPositionedParent
          data={samples.map((sample, x) => [x, sample[i]])}
          rangeX={[0, Math.max(1, samples.length - 1)]}
          rangeY={[0, peak * 1.09]}
          strokeColor={`rgb(${rgb})`}
          fillColor={`rgba(${rgb},0.25)`}
        />
      ))}
      <SampleCursor samples={samples} />
    </div>
  );
});

// Keep pointer updates local so scrubbing never redraws the two chart lines.
function SampleCursor({ samples }: { samples: Sample[] }) {
  const [position, setPosition] = useState<number>();
  const last = samples.length - 1;
  const index = Math.round((position ?? 0) * last);
  const x = last ? (index / last) * 100 : 0;

  return (
    <div
      className="PowerTrend__cursor"
      onPointerMove={(event) => {
        const { left, width } = event.currentTarget.getBoundingClientRect();
        if (width) setPosition(clamp01((event.clientX - left) / width));
      }}
      onPointerLeave={() => setPosition(undefined)}
      onPointerCancel={() => setPosition(undefined)}
    >
      {position !== undefined && (
        <>
          <div className="PowerTrend__guide" style={{ left: `${x}%` }} />
          <div
            className="PowerTrend__sample"
            role="tooltip"
            style={{ left: `${x}%`, transform: `translateX(-${x}%)` }}
          >
            {series.map(({ label, rgb }, i) => (
              <div key={label}>
                <span style={{ backgroundColor: `rgb(${rgb})` }} />
                {label}
                <strong>{samples[index][i].toLocaleString('en-US')} W</strong>
              </div>
            ))}
          </div>
        </>
      )}
    </div>
  );
}
