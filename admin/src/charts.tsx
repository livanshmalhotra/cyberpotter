import { useMemo, useRef, useState } from 'react';
import { fmtNum } from './ui';

/** "2026-12-05" → "5 Dec" */
export const shortDate = (d: string) =>
  new Date(`${d}T00:00:00Z`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', timeZone: 'UTC' });

function niceMax(v: number): number {
  if (v <= 4) return 4;
  const pow = 10 ** Math.floor(Math.log10(v));
  for (const m of [1, 2, 2.5, 5, 10]) if (m * pow >= v) return m * pow;
  return 10 * pow;
}

/**
 * One series over time: a 2px line over a light area, recessive grid, and a
 * crosshair with a tooltip on hover or keyboard focus.
 */
export function LineChart({ points, label }: { points: { date: string; value: number }[]; label: string }) {
  const W = 720;
  const H = 220;
  const pad = { l: 40, r: 12, t: 12, b: 26 };
  const ref = useRef<SVGSVGElement>(null);
  const [hover, setHover] = useState<number | null>(null);

  const { max, x, y, line, area, ticks } = useMemo(() => {
    const max = niceMax(Math.max(0, ...points.map((p) => p.value)));
    const n = points.length;
    const x = (i: number) => pad.l + (n <= 1 ? 0 : (i / (n - 1)) * (W - pad.l - pad.r));
    const y = (v: number) => pad.t + (1 - v / max) * (H - pad.t - pad.b);
    const line = points.map((p, i) => `${i ? 'L' : 'M'}${x(i).toFixed(1)},${y(p.value).toFixed(1)}`).join('');
    const area = n ? `${line}L${x(n - 1).toFixed(1)},${y(0)}L${x(0).toFixed(1)},${y(0)}Z` : '';
    const ticks = [0, 0.25, 0.5, 0.75, 1].map((f) => Math.round(max * f));
    return { max, x, y, line, area, ticks };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [points]);

  const labelEvery = Math.max(1, Math.ceil(points.length / 7));

  const onMove = (clientX: number) => {
    const box = ref.current?.getBoundingClientRect();
    if (!box || !points.length) return;
    const sx = ((clientX - box.left) / box.width) * W;
    const i = Math.round(((sx - pad.l) / (W - pad.l - pad.r)) * (points.length - 1));
    setHover(Math.max(0, Math.min(points.length - 1, i)));
  };

  const h = hover != null ? points[hover] : null;

  return (
    <div className="chart">
      <svg
        ref={ref}
        viewBox={`0 0 ${W} ${H}`}
        role="img"
        aria-label={`${label}, ${points.length} days. Highest ${fmtNum(Math.max(0, ...points.map((p) => p.value)))}.`}
        tabIndex={0}
        onMouseMove={(e) => onMove(e.clientX)}
        onMouseLeave={() => setHover(null)}
        onTouchStart={(e) => onMove(e.touches[0].clientX)}
        onTouchMove={(e) => onMove(e.touches[0].clientX)}
        onBlur={() => setHover(null)}
        onKeyDown={(e) => {
          if (e.key === 'ArrowRight') setHover((v) => Math.min(points.length - 1, (v ?? -1) + 1));
          if (e.key === 'ArrowLeft') setHover((v) => Math.max(0, (v ?? points.length) - 1));
        }}
      >
        {ticks.map((t) => (
          <g key={t}>
            <line className="grid-line" x1={pad.l} x2={W - pad.r} y1={y(t)} y2={y(t)} />
            <text className="axis-text" x={pad.l - 8} y={y(t) + 4} textAnchor="end">
              {t >= 1000 ? `${(t / 1000).toFixed(t % 1000 ? 1 : 0)}k` : t}
            </text>
          </g>
        ))}
        {points.map((p, i) =>
          i % labelEvery === 0 || i === points.length - 1 ? (
            <text key={p.date} className="axis-text" x={x(i)} y={H - 6} textAnchor={i === 0 ? 'start' : i === points.length - 1 ? 'end' : 'middle'}>
              {shortDate(p.date)}
            </text>
          ) : null,
        )}
        <path className="area" d={area} />
        <path className="series" d={line} />
        {h && hover != null && (
          <>
            <line className="cross" x1={x(hover)} x2={x(hover)} y1={pad.t} y2={H - pad.b} />
            <circle className="dot" cx={x(hover)} cy={y(h.value)} r={5} />
          </>
        )}
        {max === 0 && null}
      </svg>
      {h && hover != null && (
        <div className="tip" style={{ left: `${(x(hover) / W) * 100}%`, top: `${(y(h.value) / H) * 100}%` }}>
          <b>{fmtNum(h.value)}</b>
          {shortDate(h.date)}
        </div>
      )}
    </div>
  );
}

/** Ranked list with proportional bars, for top-N tables. */
export function BarList({ rows, empty }: { rows: { name: string; value: number; note?: string }[]; empty: string }) {
  if (!rows.length) return <div className="empty small">{empty}</div>;
  const max = Math.max(...rows.map((r) => r.value), 1);
  return (
    <div className="hbars">
      {rows.map((r, i) => (
        <div className="hbar" key={`${r.name}-${i}`} title={`${r.name}: ${fmtNum(r.value)}`}>
          <span className="name">
            {r.name}
            {r.note && <span className="muted small"> · {r.note}</span>}
          </span>
          <span className="n">{fmtNum(r.value)}</span>
          <div className="track">
            <div className="fill" style={{ width: `${(r.value / max) * 100}%` }} />
          </div>
        </div>
      ))}
    </div>
  );
}
