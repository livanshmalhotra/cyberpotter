import { Fragment, useEffect, useState } from 'react';
import { api } from '../api';
import { ErrorBox, PageHead, Pager, Spinner, fmtDateTime, useDebounced, useLoad } from '../ui';

const ACTIONS: { id: string; label: string }[] = [
  { id: '', label: 'Any action' },
  { id: 'content', label: 'Content: any' },
  { id: 'content.create', label: 'Content created' },
  { id: 'content.update', label: 'Content edited' },
  { id: 'content.publish', label: 'Content published' },
  { id: 'content.schedule', label: 'Content scheduled' },
  { id: 'content.withdraw', label: 'Content withdrawn' },
  { id: 'content.delete', label: 'Content deleted' },
  { id: 'user', label: 'App users: any' },
  { id: 'admin', label: 'Staff accounts: any' },
  { id: 'auth', label: 'Staff sign-ins and passwords' },
];

const LABELS: Record<string, string> = {
  'content.create': 'Created content',
  'content.update': 'Edited content',
  'content.publish': 'Published',
  'content.schedule': 'Scheduled',
  'content.withdraw': 'Withdrew',
  'content.draft': 'Moved to drafts',
  'content.delete': 'Deleted content',
  'user.suspend': 'Suspended a user',
  'user.reactivate': 'Reactivated a user',
  'user.delete': 'Deleted a user',
  'admin.create': 'Added staff',
  'admin.update': 'Changed staff',
  'admin.reset_password': 'Reset a staff password',
  'admin.reset_2fa': 'Reset staff 2-step',
  'auth.login': 'Signed in',
  'auth.2fa_setup': 'Set up 2-step and signed in',
  'auth.password_set': 'Chose a password',
  'auth.password_change': 'Changed password',
};

export function Audit() {
  const [action, setAction] = useState('');
  const [who, setWho] = useState('');
  const [page, setPage] = useState(1);
  const [open, setOpen] = useState<string | null>(null);
  const adminEmail = useDebounced(who.trim());
  useEffect(() => setPage(1), [action, adminEmail]);
  const { data, error, loading, reload } = useLoad(() => api.audit({ action, adminEmail, page }), [action, adminEmail, page]);

  return (
    <>
      <PageHead title="Audit log" sub="Every change staff make, newest first. Entries can't be edited or removed." />
      <div className="filters">
        <select className="input" value={action} onChange={(e) => setAction(e.target.value)} aria-label="Action">
          {ACTIONS.map((a) => (
            <option key={a.id} value={a.id}>
              {a.label}
            </option>
          ))}
        </select>
        <input className="input search" type="search" placeholder="Staff email" value={who} onChange={(e) => setWho(e.target.value)} aria-label="Staff email" />
      </div>
      <div className="card">
        {error ? (
          <ErrorBox text={error} onRetry={reload} />
        ) : loading && !data ? (
          <Spinner />
        ) : !data?.items.length ? (
          <div className="empty">Nothing recorded yet for these filters.</div>
        ) : (
          <>
            <div className="table-wrap" style={{ opacity: loading ? 0.6 : 1 }}>
              <table>
                <thead>
                  <tr>
                    <th>When</th>
                    <th>Who</th>
                    <th>What</th>
                    <th>On</th>
                    <th />
                  </tr>
                </thead>
                <tbody>
                  {data.items.map((r) => {
                    const hasDetail = r.before != null || r.after != null;
                    return (
                      <Fragment key={r.id}>
                        <tr>
                          <td className="small nowrap">{fmtDateTime(r.createdAt)}</td>
                          <td className="small">{r.adminEmail}</td>
                          <td>
                            {LABELS[r.action] ?? r.action}
                            <div className="small muted mono">{r.action}</div>
                          </td>
                          <td className="small">
                            {r.targetType === 'content' && r.targetId ? (
                              <a className="mono" href={`#/content/${encodeURIComponent(r.targetId)}`}>
                                {r.targetId}
                              </a>
                            ) : (
                              <span className="mono muted">{r.targetType ? `${r.targetType} ${r.targetId?.slice(0, 8) ?? ''}` : '—'}</span>
                            )}
                          </td>
                          <td>
                            {hasDetail && (
                              <button className="btn sm ghost" aria-expanded={open === r.id} onClick={() => setOpen(open === r.id ? null : r.id)}>
                                {open === r.id ? 'Hide' : 'Details'}
                              </button>
                            )}
                          </td>
                        </tr>
                        {open === r.id && (
                          <tr>
                            <td colSpan={5}>
                              <div className="grid grid-2">
                                <div>
                                  <div className="small muted" style={{ marginBottom: 4 }}>Before</div>
                                  <pre className="json">{r.before == null ? '—' : JSON.stringify(r.before, null, 2)}</pre>
                                </div>
                                <div>
                                  <div className="small muted" style={{ marginBottom: 4 }}>After</div>
                                  <pre className="json">{r.after == null ? '—' : JSON.stringify(r.after, null, 2)}</pre>
                                </div>
                              </div>
                            </td>
                          </tr>
                        )}
                      </Fragment>
                    );
                  })}
                </tbody>
              </table>
            </div>
            <Pager page={data.page} pageSize={data.pageSize} total={data.total} onPage={setPage} />
          </>
        )}
      </div>
    </>
  );
}
