import { useState } from 'react';
import { api } from '../api';
import type { Audience, ContentSummary } from '../types';
import { ErrorBox, Icon, PageHead, Spinner, fmtDateTime, go, timeAgo, useApp, useDebounced, useLabels, useLoad } from '../ui';

const STATUSES = [
  { id: '', label: 'Any status' },
  { id: 'live', label: 'Live in the app' },
  { id: 'scheduled', label: 'Scheduled' },
  { id: 'draft', label: 'Drafts' },
  { id: 'withdrawn', label: 'Withdrawn' },
];

export function StatusBadge({ item }: { item: Pick<ContentSummary, 'status' | 'live' | 'publishAt'> }) {
  if (item.live) return <span className="badge live">Live</span>;
  if (item.status === 'scheduled')
    return (
      <span className="badge scheduled" title={fmtDateTime(item.publishAt)}>
        Scheduled
      </span>
    );
  if (item.status === 'withdrawn') return <span className="badge withdrawn">Withdrawn</span>;
  return <span className="badge draft">Draft</span>;
}

export function useAudienceText() {
  const L = useLabels();
  return (a: Audience) => {
    if (a.all) return 'All users';
    const parts = [...a.userTypes.map(L.userType), ...a.ageBands.map((b) => `${L.ageBand(b)} yrs`)];
    return parts.length ? parts.join(', ') : 'Nobody (not shown)';
  };
}

export function ContentList() {
  const { meta, can } = useApp();
  const L = useLabels();
  const audienceText = useAudienceText();
  const [status, setStatus] = useState('');
  const [type, setType] = useState('');
  const [categoryId, setCategoryId] = useState('');
  const [q, setQ] = useState('');
  const query = useDebounced(q.trim());
  const { data, error, loading, reload } = useLoad(() => api.contentList({ status, type, categoryId, q: query }), [status, type, categoryId, query]);

  return (
    <>
      <PageHead title="Content" sub="Scam alerts, tips, Cyber Shorts, articles and action guides in the app">
        {can('content.write') && (
          <a className="btn primary" href="#/content/new">
            <Icon name="plus" /> New content
          </a>
        )}
      </PageHead>

      <div className="filters">
        <input className="input search" type="search" placeholder="Search titles" value={q} onChange={(e) => setQ(e.target.value)} aria-label="Search titles" />
        <select className="input" value={status} onChange={(e) => setStatus(e.target.value)} aria-label="Status">
          {STATUSES.map((s) => (
            <option key={s.id} value={s.id}>
              {s.label}
            </option>
          ))}
        </select>
        <select className="input" value={type} onChange={(e) => setType(e.target.value)} aria-label="Type">
          <option value="">Any type</option>
          {meta.contentTypes.map((t) => (
            <option key={t.id} value={t.id}>
              {t.label}
            </option>
          ))}
        </select>
        <select className="input" value={categoryId} onChange={(e) => setCategoryId(e.target.value)} aria-label="Topic">
          <option value="">Any topic</option>
          {meta.categories.map((c) => (
            <option key={c.id} value={c.id}>
              {c.name}
            </option>
          ))}
        </select>
      </div>

      <div className="card">
        {error ? (
          <ErrorBox text={error} onRetry={reload} />
        ) : loading && !data ? (
          <Spinner />
        ) : !data?.items.length ? (
          <div className="empty">
            <p>No content matches these filters.</p>
          </div>
        ) : (
          <>
            <div className="small muted" style={{ marginBottom: 8 }}>
              {data.items.length} item{data.items.length === 1 ? '' : 's'}
            </div>
            <div className="table-wrap" style={{ opacity: loading ? 0.6 : 1 }}>
              <table>
                <thead>
                  <tr>
                    <th>Title</th>
                    <th>Type</th>
                    <th>Topic</th>
                    <th>For</th>
                    <th>Status</th>
                    <th>Changed</th>
                  </tr>
                </thead>
                <tbody>
                  {data.items.map((c) => (
                    <tr key={c.id} className="clickable" onClick={() => go(`/content/${encodeURIComponent(c.id)}`)}>
                      <td className="title-cell" style={{ minWidth: 260 }}>
                        <a href={`#/content/${encodeURIComponent(c.id)}`} onClick={(e) => e.stopPropagation()} style={{ textDecoration: 'none' }}>
                          <b>{c.title}</b>
                        </a>
                        <span className="small muted">
                          {c.languages.map((l) => l.toUpperCase()).join(' · ')}
                          {c.requiresLogin && ' · sign-in only'}
                        </span>
                      </td>
                      <td className="nowrap">
                        {L.type(c.type)}
                        {c.type === 'alert' && c.severity !== 'info' && (
                          <>
                            {' '}
                            <span className={`badge plain ${c.severity}`}>{L.severity(c.severity)}</span>
                          </>
                        )}
                      </td>
                      <td>{L.category(c.categoryId)}</td>
                      <td className="small" style={{ maxWidth: 220 }}>
                        {audienceText(c.audience)}
                      </td>
                      <td>
                        <StatusBadge item={c} />
                      </td>
                      <td className="nowrap small muted" title={fmtDateTime(c.updatedAt)}>
                        {timeAgo(c.updatedAt)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </>
        )}
      </div>
    </>
  );
}
