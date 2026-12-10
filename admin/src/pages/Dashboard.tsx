import { useState } from 'react';
import { api } from '../api';
import { BarList, LineChart, shortDate } from '../charts';
import type { Analytics, DailyRow, KeyCount } from '../types';
import { ErrorBox, PageHead, Spinner, fmtDateTime, fmtNum, useApp, useLabels, useLoad } from '../ui';

const METRICS: { key: keyof Omit<DailyRow, 'date'>; label: string }[] = [
  { key: 'active', label: 'Active people' },
  { key: 'newUsers', label: 'New sign-ups' },
  { key: 'opens', label: 'App opens' },
  { key: 'views', label: 'Content views' },
  { key: 'searches', label: 'Searches' },
  { key: 'chatbot', label: 'Chatbot messages' },
];

const HELPLINE_NAMES: Record<string, string> = {
  '1930': '1930 Cyber Crime Helpline',
  '112': '112 Emergency',
  '1098': '1098 Childline',
  '181': '181 Women Helpline',
  '14416': '14416 Tele-MANAS',
  portal: 'cybercrime.gov.in',
  chakshu: 'Chakshu (Sanchar Saathi)',
};

const PLATFORM_NAMES: Record<string, string> = { android: 'Android', ios: 'iPhone', web: 'Web' };
const INSTITUTE_NAMES: Record<string, string> = { school: 'School', college: 'College', coaching: 'Coaching', work: 'Workplace' };

export function Dashboard() {
  const { me, can } = useApp();
  const L = useLabels();
  const [days, setDays] = useState(30);
  const [metric, setMetric] = useState<(typeof METRICS)[number]['key']>('active');
  const [asTable, setAsTable] = useState(false);
  const { data, error, loading, reload } = useLoad(() => api.analytics(days), [days]);

  const head = (
    <PageHead title={`Hello, ${me.name.split(' ')[0]}`} sub={data ? `Figures for ${shortDate(data.range.from)} – ${shortDate(data.range.to)}, India time` : 'How people are using Cyber Potter'}>
      <div className="seg" role="group" aria-label="Time range">
        {[7, 30, 90].map((d) => (
          <button key={d} aria-pressed={days === d} onClick={() => setDays(d)}>
            {d} days
          </button>
        ))}
      </div>
    </PageHead>
  );

  if (loading && !data) return <>{head}<Spinner /></>;
  if (error && !data) return <>{head}<ErrorBox text={error} onRetry={reload} /></>;
  if (!data) return null;
  const a: Analytics = data;
  const t = a.totals;
  const m = METRICS.find((x) => x.key === metric)!;
  const series = a.daily.map((d) => ({ date: d.date, value: d[metric] }));
  const keyRows = (rows: KeyCount[], name: (k: string) => string) =>
    [...rows].sort((x, y) => y.count - x.count).map((r) => ({ name: r.key === 'unknown' ? 'Not set' : name(r.key), value: r.count }));

  return (
    <div style={{ opacity: loading ? 0.6 : 1, transition: 'opacity .15s' }}>
      {head}

      <div className="grid grid-4">
        <Stat label="Registered users" value={t.users} sub={`+${fmtNum(t.newUsers)} in ${a.range.days} days`} />
        <Stat label="Active today" value={t.activeToday} sub={`${fmtNum(t.active7d)} in the last 7 days`} />
        <Stat label={`Active in ${a.range.days} days`} value={t.activeInRange} sub="Signed-in people and guest devices" />
        <Stat label="Live content" value={a.content.live} sub={`${a.content.scheduled} scheduled · ${a.content.draft} drafts`} />
      </div>

      <div className="card" style={{ marginTop: 16 }}>
        <div className="card-head">
          <h2>{m.label} per day</h2>
          <div className="row">
            <select className="input" style={{ width: 'auto', minHeight: 34, padding: '4px 10px' }} value={metric} onChange={(e) => setMetric(e.target.value as typeof metric)} aria-label="Measure">
              {METRICS.map((x) => (
                <option key={x.key} value={x.key}>
                  {x.label}
                </option>
              ))}
            </select>
            <button className="btn sm" onClick={() => setAsTable((v) => !v)}>
              {asTable ? 'Show chart' : 'Show table'}
            </button>
          </div>
        </div>
        {asTable ? (
          <div className="table-wrap" style={{ maxHeight: 320, overflowY: 'auto' }}>
            <table>
              <thead>
                <tr>
                  <th>Date</th>
                  {METRICS.map((x) => (
                    <th key={x.key} className="num">
                      {x.label}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {[...a.daily].reverse().map((d) => (
                  <tr key={d.date}>
                    <td className="nowrap">{shortDate(d.date)}</td>
                    {METRICS.map((x) => (
                      <td key={x.key} className="num">
                        {fmtNum(d[x.key])}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <LineChart points={series} label={`${m.label} per day`} />
        )}
      </div>

      <div className="grid grid-4" style={{ marginTop: 16 }}>
        <Stat label="Content views" value={t.contentViews} sub={`${fmtNum(t.shortViews)} Cyber Short views`} />
        <Stat label="Searches" value={t.searches} sub={`${fmtNum(t.chatbotMessages)} chatbot messages`} />
        <Stat label="Helpline taps" value={t.helplineTaps} sub={`${fmtNum(t.reportGuides)} reporting guides opened`} />
        <Stat label="Expert requests" value={t.expertRequests} sub={`${fmtNum(t.shares)} shares`} />
      </div>

      <div className="grid grid-2" style={{ marginTop: 16 }}>
        <div className="card">
          <div className="card-head">
            <h2>Most-read content</h2>
            {can('content.read') && <a href="#/content" className="small">All content</a>}
          </div>
          <BarList
            empty="No content views yet in this period."
            rows={a.topContent.map((c) => ({ name: c.title, value: c.views, note: c.type ? L.type(c.type) : undefined }))}
          />
        </div>
        <div className="card">
          <div className="card-head">
            <h2>What people search for</h2>
            <span className="small muted">“no results” shows gaps to write about</span>
          </div>
          <BarList
            empty="No searches yet in this period."
            rows={a.topSearches.map((s) => ({ name: s.query, value: s.count, note: s.noResults ? `${s.noResults} with no results` : undefined }))}
          />
        </div>
      </div>

      <div className="grid grid-3" style={{ marginTop: 16 }}>
        <div className="card">
          <div className="card-head"><h2>Users by type</h2></div>
          <BarList empty="No users yet." rows={keyRows(a.users.byType, L.userType)} />
        </div>
        <div className="card">
          <div className="card-head"><h2>Users by age</h2></div>
          <BarList empty="No users yet." rows={keyRows(a.users.byAge, L.ageBand).sort((x, y) => x.name.localeCompare(y.name, 'en', { numeric: true }))} />
        </div>
        <div className="card">
          <div className="card-head"><h2>Helplines tapped</h2></div>
          <BarList empty="No helpline taps yet in this period." rows={a.helplines.map((h) => ({ name: HELPLINE_NAMES[h.helpline] ?? h.helpline, value: h.taps }))} />
        </div>
      </div>

      <div className="grid grid-3" style={{ marginTop: 16 }}>
        <div className="card">
          <div className="card-head"><h2>Institute type</h2></div>
          <BarList empty="No institutes yet." rows={keyRows(a.users.byInstituteCategory, (k) => INSTITUTE_NAMES[k] ?? k)} />
        </div>
        <div className="card">
          <div className="card-head">
            <h2>Top institutes</h2>
          </div>
          <BarList empty={`Institutes appear here once ${a.users.minInstituteGroup} or more users share one, so no child can be singled out.`} rows={a.users.topInstitutes.map((i) => ({ name: i.name, value: i.count, note: INSTITUTE_NAMES[i.category] }))} />
        </div>
        <div className="card">
          <div className="card-head"><h2>Devices</h2></div>
          <BarList empty="No devices yet." rows={keyRows(a.devices, (k) => PLATFORM_NAMES[k] ?? k)} />
        </div>
      </div>

      <p className="small muted" style={{ marginTop: 16 }}>
        Updated {fmtDateTime(a.generatedAt)}. {fmtNum(t.suspendedUsers)} suspended and {fmtNum(t.deletedUsers)} deleted accounts are not counted as users.
      </p>
    </div>
  );
}

function Stat({ label, value, sub }: { label: string; value: number; sub?: string }) {
  return (
    <div className="card stat">
      <div className="label">{label}</div>
      <div className="value">{fmtNum(value)}</div>
      {sub && <div className="sub">{sub}</div>}
    </div>
  );
}
