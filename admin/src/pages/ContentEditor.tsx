import { useEffect, useMemo, useState } from 'react';
import { api, ApiError } from '../api';
import type { ContentItem, ItemText, Section, Tone } from '../types';
import {
  Confirm,
  ErrorBox,
  Field,
  Icon,
  Spinner,
  errorText,
  fmtDateTime,
  fromLocalInput,
  go,
  toLocalInput,
  useApp,
  useLabels,
  useLoad,
  useToast,
} from '../ui';
import { StatusBadge, useAudienceText } from './ContentList';

const LANGUAGE_NAMES: Record<string, string> = {
  en: 'English',
  hi: 'हिन्दी Hindi',
  bn: 'বাংলা Bengali',
  mr: 'मराठी Marathi',
  ta: 'தமிழ் Tamil',
  te: 'తెలుగు Telugu',
  kn: 'ಕನ್ನಡ Kannada',
  gu: 'ગુજરાતી Gujarati',
};

const TONES: { id: Tone; label: string }[] = [
  { id: 'normal', label: 'Normal' },
  { id: 'caution', label: 'Warning (orange)' },
  { id: 'action', label: 'What to do (blue)' },
];

const emptyText = (): ItemText => ({ title: '', summary: '', sections: [], frames: [] });
const emptySection = (): Section => ({ heading: '', body: '', bullets: [], tone: 'normal' });

function blankItem(): ContentItem {
  return {
    id: '',
    type: 'alert',
    categoryId: '',
    severity: 'info',
    audience: { all: true, userTypes: [], ageBands: [] },
    keywords: [],
    requiresLogin: false,
    status: 'draft',
    publishAt: null,
    readMinutes: 2,
    relatedId: null,
    updatedAt: '',
    text: { en: { ...emptyText(), sections: [emptySection()] } },
  };
}

/** What the server is sent: empty lines and empty sections dropped. */
function toBody(item: ContentItem, keywords: string): Partial<ContentItem> {
  const text: Record<string, ItemText> = {};
  for (const [lang, t] of Object.entries(item.text)) {
    const isShort = item.type === 'short';
    text[lang] = {
      title: t.title,
      summary: t.summary,
      sections: isShort
        ? []
        : t.sections.map((s) => ({
            heading: s.heading,
            body: s.body?.trim() ? s.body : null,
            bullets: s.bullets.map((b) => b.trim()).filter(Boolean),
            tone: s.tone,
          })),
      frames: isShort ? t.frames.map((f) => f.trim()).filter(Boolean) : [],
    };
  }
  return {
    type: item.type,
    categoryId: item.categoryId,
    severity: item.type === 'alert' ? item.severity : 'info',
    audience: item.audience,
    keywords: keywords.split(',').map((k) => k.trim()).filter(Boolean),
    requiresLogin: item.requiresLogin,
    status: item.status,
    publishAt: item.publishAt,
    readMinutes: item.readMinutes,
    relatedId: item.relatedId || null,
    text,
  };
}

export function ContentEditor({ id }: { id: string | null }) {
  const { meta, can } = useApp();
  const L = useLabels();
  const toast = useToast();
  const audienceText = useAudienceText();
  const canWrite = can('content.write');
  const isNew = id == null;

  const loaded = useLoad(() => (id ? api.content(id) : Promise.resolve(blankItem())), [id]);
  const guides = useLoad(() => api.contentList({ type: 'guide' }), []);

  const [item, setItem] = useState<ContentItem | null>(null);
  const [keywords, setKeywords] = useState('');
  const [lang, setLang] = useState('en');
  const [dirty, setDirty] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fields, setFields] = useState<Record<string, string>>({});
  const [scheduleAt, setScheduleAt] = useState('');
  const [confirm, setConfirm] = useState<null | 'withdraw' | 'delete'>(null);

  useEffect(() => {
    if (!loaded.data) return;
    setItem(loaded.data);
    setKeywords(loaded.data.keywords.join(', '));
    setScheduleAt(toLocalInput(loaded.data.status === 'scheduled' ? loaded.data.publishAt : null));
    setDirty(false);
  }, [loaded.data]);

  useEffect(() => {
    if (!dirty) return;
    const warn = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener('beforeunload', warn);
    return () => window.removeEventListener('beforeunload', warn);
  }, [dirty]);

  const guideOptions = useMemo(() => (guides.data?.items ?? []).filter((g) => g.id !== item?.id), [guides.data, item?.id]);

  if (loaded.error) return <ErrorBox text={loaded.error} onRetry={loaded.reload} />;
  if (!item) return <Spinner />;

  const ro = !canWrite;
  const t = item.text[lang] ?? emptyText();
  const err = (k: string) => fields[k];

  const patch = (p: Partial<ContentItem>) => {
    setItem({ ...item, ...p });
    setDirty(true);
  };
  const patchText = (p: Partial<ItemText>) => patch({ text: { ...item.text, [lang]: { ...t, ...p } } });
  const patchSection = (i: number, p: Partial<Section>) =>
    patchText({ sections: t.sections.map((s, j) => (j === i ? { ...s, ...p } : s)) });
  const moveSection = (i: number, d: -1 | 1) => {
    const s = [...t.sections];
    [s[i], s[i + d]] = [s[i + d], s[i]];
    patchText({ sections: s });
  };
  const toggle = (list: string[], v: string) => (list.includes(v) ? list.filter((x) => x !== v) : [...list, v]);

  const showError = (e: unknown) => {
    setError(errorText(e));
    if (e instanceof ApiError) {
      setFields(e.fields);
      // Jump to the language tab that has the first problem.
      const first = Object.keys(e.fields).find((k) => k.startsWith('text.'));
      const l = first?.split('.')[1];
      if (l && item.text[l]) setLang(l);
    }
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  /** Saves the form. A scheduled item that has already gone live is kept live. */
  async function save(next?: Partial<ContentItem>): Promise<ContentItem> {
    let status = next?.status ?? item!.status;
    const publishAt = next && 'publishAt' in next ? next.publishAt! : item!.publishAt;
    if (status === 'scheduled' && publishAt && new Date(publishAt) <= new Date()) status = 'published';
    const body = toBody({ ...item!, status, publishAt }, keywords);
    return isNew ? api.createContent(body) : api.updateContent(item!.id, body);
  }

  async function act(fn: () => Promise<ContentItem | void>, done: string) {
    setBusy(true);
    setError(null);
    setFields({});
    try {
      const r = await fn();
      setDirty(false);
      toast(done);
      if (r && isNew) go(`/content/${encodeURIComponent(r.id)}`);
      else if (r) {
        setItem(r);
        setKeywords(r.keywords.join(', '));
        setScheduleAt(toLocalInput(r.status === 'scheduled' ? r.publishAt : null));
      }
    } catch (e) {
      showError(e);
    } finally {
      setBusy(false);
    }
  }

  const saveOnly = () => act(() => save(), isNew ? 'Saved as a draft.' : 'Changes saved.');
  const publishNow = () =>
    act(async () => {
      if (isNew) return save({ status: 'published', publishAt: null });
      if (dirty) await save();
      return api.publish(item.id);
    }, 'Published. It shows in the app now.');
  const schedule = () => {
    const at = fromLocalInput(scheduleAt);
    if (!at || new Date(at) <= new Date()) {
      setFields({ publishAt: 'Choose a time in the future, or publish now.' });
      setError('Choose a time in the future, or publish now.');
      return;
    }
    return act(async () => {
      if (isNew) return save({ status: 'scheduled', publishAt: at });
      if (dirty) await save();
      return api.publish(item.id, at);
    }, `Scheduled for ${fmtDateTime(at)}.`);
  };
  const toDraft = () =>
    act(async () => {
      if (dirty) await save();
      return api.toDraft(item.id);
    }, 'Moved to drafts.');

  const languages = Object.keys(item.text);
  const missingLangs = meta.languages.filter((l) => !languages.includes(l));
  const isShort = item.type === 'short';
  const live = !!item.live;

  return (
    <>
      <div className="page-head">
        <div>
          <a href="#/content" className="small row" style={{ gap: 4, textDecoration: 'none', marginBottom: 6 }}>
            <Icon name="back" /> All content
          </a>
          <h1>{isNew ? 'New content' : item.text.en?.title || 'Untitled'}</h1>
          {!isNew && (
            <p className="row" style={{ gap: 8 }}>
              <StatusBadge item={{ status: item.status, live, publishAt: item.publishAt }} />
              <span className="small muted mono">{item.id}</span>
              <span className="small muted">· changed {fmtDateTime(item.updatedAt)}</span>
            </p>
          )}
        </div>
      </div>

      {ro && <div className="alert info" style={{ marginBottom: 16 }}>You can view content. Your role can't change it.</div>}
      {error && (
        <div className="alert error" role="alert" style={{ marginBottom: 16 }}>
          <b>{error}</b>
          {Object.keys(fields).length > 1 && (
            <ul style={{ margin: '6px 0 0', paddingLeft: 18 }}>
              {Object.entries(fields).map(([k, v]) => (
                <li key={k}>{v}</li>
              ))}
            </ul>
          )}
        </div>
      )}

      <div className="editor">
        <fieldset disabled={ro || busy} style={{ border: 0, padding: 0, margin: 0, minWidth: 0 }} className="stack">
          {/* Basics */}
          <div className="card stack">
            <h2>Basics</h2>
            <div className="grid grid-2">
              <Field label="Type" htmlFor="type" error={err('type')}>
                <select id="type" className="input" value={item.type} disabled={!isNew} onChange={(e) => patch({ type: e.target.value })}>
                  {meta.contentTypes.map((x) => (
                    <option key={x.id} value={x.id}>
                      {x.label}
                    </option>
                  ))}
                </select>
              </Field>
              <Field label="Topic" htmlFor="cat" error={err('categoryId')}>
                <select id="cat" className="input" value={item.categoryId} aria-invalid={!!err('categoryId')} onChange={(e) => patch({ categoryId: e.target.value })}>
                  <option value="">Choose a topic…</option>
                  {meta.categories.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
                </select>
              </Field>
              {item.type === 'alert' && (
                <Field label="How serious" htmlFor="sev" hint="Urgent alerts show at the top of the home screen." error={err('severity')}>
                  <select id="sev" className="input" value={item.severity} onChange={(e) => patch({ severity: e.target.value })}>
                    {meta.severities.map((s) => (
                      <option key={s.id} value={s.id}>
                        {s.label}
                      </option>
                    ))}
                  </select>
                </Field>
              )}
              {!isShort && (
                <Field label="Reading time (minutes)" htmlFor="mins" error={err('readMinutes')}>
                  <input id="mins" className="input" type="number" min={1} max={60} value={item.readMinutes} onChange={(e) => patch({ readMinutes: Number(e.target.value) })} />
                </Field>
              )}
              {item.type !== 'guide' && (
                <Field label="Linked action guide" htmlFor="rel" hint={`Shown as “What do I do now?” at the end.`} error={err('relatedId')}>
                  <select id="rel" className="input" value={item.relatedId ?? ''} onChange={(e) => patch({ relatedId: e.target.value || null })}>
                    <option value="">None</option>
                    {guideOptions.map((g) => (
                      <option key={g.id} value={g.id}>
                        {g.title}
                      </option>
                    ))}
                  </select>
                </Field>
              )}
              <Field label="Search words" htmlFor="kw" hint="Comma-separated, in everyday words people type: kyc, sim block, refund" error={err('keywords')}>
                <input id="kw" className="input" value={keywords} onChange={(e) => { setKeywords(e.target.value); setDirty(true); }} />
              </Field>
            </div>
            <label className="check">
              <input type="checkbox" checked={item.requiresLogin} onChange={(e) => patch({ requiresLogin: e.target.checked })} />
              Sign-in needed to read the full text (guests see the title and summary)
            </label>
          </div>

          {/* Audience */}
          <div className="card stack">
            <div>
              <h2>Who sees this</h2>
              {err('audience') && <div className="err small" style={{ color: 'var(--danger)', marginTop: 4 }}>{err('audience')}</div>}
            </div>
            <label className="check">
              <input type="checkbox" checked={item.audience.all} onChange={(e) => patch({ audience: { all: e.target.checked, userTypes: [], ageBands: [] } })} />
              All users, including guests
            </label>
            {!item.audience.all && (
              <>
                <div className="field">
                  <span className="label">User types</span>
                  <div className="chips">
                    {meta.userTypes.map((u) => (
                      <button type="button" key={u.id} className="chip" aria-pressed={item.audience.userTypes.includes(u.id)} onClick={() => patch({ audience: { ...item.audience, userTypes: toggle(item.audience.userTypes, u.id) } })}>
                        {u.label}
                      </button>
                    ))}
                  </div>
                </div>
                <div className="field">
                  <span className="label">Age groups</span>
                  <div className="chips">
                    {meta.ageBands.map((b) => (
                      <button type="button" key={b.id} className="chip" aria-pressed={item.audience.ageBands.includes(b.id)} onClick={() => patch({ audience: { ...item.audience, ageBands: toggle(item.audience.ageBands, b.id) } })}>
                        {b.label}
                      </button>
                    ))}
                  </div>
                </div>
                <p className="small muted" style={{ margin: 0 }}>
                  When you choose both, a person must match both. Guests only see “All users” content. Now showing to: <b>{audienceText(item.audience)}</b>
                </p>
              </>
            )}
          </div>

          {/* Text per language */}
          <div className="card">
            <h2 style={{ marginBottom: 12 }}>Text</h2>
            <div className="tabs" role="tablist">
              {languages.map((l) => (
                <button type="button" role="tab" key={l} aria-selected={lang === l} onClick={() => setLang(l)}>
                  {LANGUAGE_NAMES[l] ?? l}
                  {Object.keys(fields).some((k) => k.startsWith(`text.${l}`)) && <span className="dot" style={{ background: 'var(--danger)' }} />}
                </button>
              ))}
              {!ro && missingLangs.length > 0 && (
                <select
                  className="input"
                  style={{ width: 'auto', minHeight: 32, padding: '2px 8px', marginLeft: 'auto', fontSize: 13 }}
                  value=""
                  aria-label="Add a language"
                  onChange={(e) => {
                    const l = e.target.value;
                    if (!l) return;
                    const en = item.text.en ?? emptyText();
                    // Start from the English structure so translators fill in the same sections.
                    patch({ text: { ...item.text, [l]: { title: '', summary: '', sections: en.sections.map((s) => ({ ...s })), frames: [...en.frames] } } });
                    setLang(l);
                  }}
                >
                  <option value="">+ Add language</option>
                  {missingLangs.map((l) => (
                    <option key={l} value={l}>
                      {LANGUAGE_NAMES[l] ?? l}
                    </option>
                  ))}
                </select>
              )}
            </div>

            {lang !== 'en' && (
              <div className="row" style={{ marginBottom: 12 }}>
                <span className="small muted spacer">Copied from English to translate. Anything left out falls back to English in the app.</span>
                {!ro && (
                  <button
                    type="button"
                    className="btn danger sm"
                    onClick={() => {
                      const rest = { ...item.text };
                      delete rest[lang];
                      patch({ text: rest });
                      setLang('en');
                    }}
                  >
                    Remove {LANGUAGE_NAMES[lang]?.split(' ').pop()}
                  </button>
                )}
              </div>
            )}

            <div className="stack">
              <Field label="Title" htmlFor="title" error={err(`text.${lang}.title`)}>
                <input id="title" className="input" maxLength={140} value={t.title} aria-invalid={!!err(`text.${lang}.title`)} onChange={(e) => patchText({ title: e.target.value })} />
              </Field>
              <Field label="Short summary" htmlFor="summary" hint="One or two sentences shown on cards." error={err(`text.${lang}.summary`)}>
                <textarea id="summary" className="input" rows={2} maxLength={400} value={t.summary} aria-invalid={!!err(`text.${lang}.summary`)} onChange={(e) => patchText({ summary: e.target.value })} />
              </Field>

              {isShort ? (
                <div className="field">
                  <span className="label">Caption frames</span>
                  <span className="hint">Each frame shows for a few seconds in the Cyber Short. Keep them short.</span>
                  {err(`text.${lang}.frames`) && <span className="err">{err(`text.${lang}.frames`)}</span>}
                  {t.frames.map((f, i) => (
                    <div className="row" key={i} style={{ alignItems: 'flex-start' }}>
                      <span className="small muted" style={{ width: 22, paddingTop: 10 }}>{i + 1}</span>
                      <textarea className="input spacer" rows={2} maxLength={300} value={f} onChange={(e) => patchText({ frames: t.frames.map((x, j) => (j === i ? e.target.value : x)) })} aria-label={`Frame ${i + 1}`} />
                      {!ro && (
                        <button type="button" className="icon-btn" aria-label={`Remove frame ${i + 1}`} onClick={() => patchText({ frames: t.frames.filter((_, j) => j !== i) })}>
                          <Icon name="trash" />
                        </button>
                      )}
                    </div>
                  ))}
                  {!ro && t.frames.length < 20 && (
                    <button type="button" className="btn sm" style={{ alignSelf: 'flex-start' }} onClick={() => patchText({ frames: [...t.frames, ''] })}>
                      <Icon name="plus" /> Add frame
                    </button>
                  )}
                </div>
              ) : (
                <div className="field">
                  <span className="label">Sections</span>
                  {err(`text.${lang}.sections`) && <span className="err">{err(`text.${lang}.sections`)}</span>}
                  {t.sections.map((s, i) => {
                    const f = `text.${lang}.sections[${i}]`;
                    return (
                      <div className="section-box" key={i}>
                        <div className="row">
                          <b className="spacer">Section {i + 1}</b>
                          <select className="input" style={{ width: 'auto', minHeight: 32, padding: '2px 8px', fontSize: 13 }} value={s.tone} onChange={(e) => patchSection(i, { tone: e.target.value as Tone })} aria-label="Section style">
                            {TONES.map((x) => (
                              <option key={x.id} value={x.id}>
                                {x.label}
                              </option>
                            ))}
                          </select>
                          {!ro && (
                            <>
                              <button type="button" className="icon-btn" disabled={i === 0} aria-label="Move up" onClick={() => moveSection(i, -1)}>
                                <Icon name="up" />
                              </button>
                              <button type="button" className="icon-btn" disabled={i === t.sections.length - 1} aria-label="Move down" onClick={() => moveSection(i, 1)}>
                                <Icon name="down" />
                              </button>
                              <button type="button" className="icon-btn" aria-label={`Remove section ${i + 1}`} onClick={() => patchText({ sections: t.sections.filter((_, j) => j !== i) })}>
                                <Icon name="trash" />
                              </button>
                            </>
                          )}
                        </div>
                        <div className="stack">
                          <Field label="Heading" error={err(`${f}.heading`)}>
                            <input className="input" maxLength={120} value={s.heading} onChange={(e) => patchSection(i, { heading: e.target.value })} />
                          </Field>
                          <Field label="Text" error={err(`${f}.body`)}>
                            <textarea className="input" rows={3} maxLength={5000} value={s.body ?? ''} onChange={(e) => patchSection(i, { body: e.target.value })} />
                          </Field>
                          <Field label="Points" hint="One per line. Shown as a list." error={err(`${f}.bullets`)}>
                            <textarea className="input" rows={3} value={s.bullets.join('\n')} onChange={(e) => patchSection(i, { bullets: e.target.value.split('\n') })} />
                          </Field>
                        </div>
                      </div>
                    );
                  })}
                  {!ro && t.sections.length < 20 && (
                    <button type="button" className="btn sm" style={{ alignSelf: 'flex-start' }} onClick={() => patchText({ sections: [...t.sections, emptySection()] })}>
                      <Icon name="plus" /> Add section
                    </button>
                  )}
                </div>
              )}
            </div>
          </div>
        </fieldset>

        {/* Publishing and preview */}
        <aside className="stack">
          {canWrite && (
            <div className="card stack">
              <h2>Publish</h2>
              {!isNew && (
                <div className="small">
                  {live ? (
                    <>Live in the app since {fmtDateTime(item.publishAt)}.</>
                  ) : item.status === 'scheduled' ? (
                    <>Goes live {fmtDateTime(item.publishAt)}.</>
                  ) : item.status === 'withdrawn' ? (
                    <>Withdrawn: nobody sees it in the app.</>
                  ) : (
                    <>Draft: only staff can see it.</>
                  )}
                </div>
              )}
              {dirty && <div className="alert warn small">You have unsaved changes.</div>}

              <button className="btn primary block" disabled={busy || (!dirty && !isNew)} onClick={saveOnly}>
                {busy ? 'Saving…' : isNew ? 'Save as draft' : 'Save changes'}
              </button>
              {!live && (
                <button className="btn block" disabled={busy} onClick={publishNow}>
                  Publish now
                </button>
              )}
              {!live && (
                <div className="field">
                  <label htmlFor="when">Or schedule for</label>
                  <input id="when" className="input" type="datetime-local" value={scheduleAt} aria-invalid={!!err('publishAt')} onChange={(e) => setScheduleAt(e.target.value)} />
                  {err('publishAt') && <span className="err">{err('publishAt')}</span>}
                  <button className="btn block" disabled={busy || !scheduleAt} onClick={schedule}>
                    {item.status === 'scheduled' ? 'Change schedule' : 'Schedule'}
                  </button>
                </div>
              )}
              {!isNew && (live || item.status === 'scheduled') && (
                <button className="btn danger block" disabled={busy} onClick={() => setConfirm('withdraw')}>
                  {live ? 'Withdraw from the app' : 'Cancel schedule (withdraw)'}
                </button>
              )}
              {!isNew && item.status === 'withdrawn' && (
                <button className="btn block" disabled={busy} onClick={toDraft}>
                  Move back to drafts
                </button>
              )}
              {!isNew && (item.status === 'draft' || item.status === 'withdrawn') && (
                <button className="btn ghost block" style={{ color: 'var(--danger)' }} disabled={busy} onClick={() => setConfirm('delete')}>
                  Delete for good
                </button>
              )}
            </div>
          )}

          <div className="card">
            <div className="card-head">
              <h2>Preview</h2>
              <span className="small muted">{LANGUAGE_NAMES[lang]?.split(' ').pop()}</span>
            </div>
            <div className="preview-phone">
              <div className="row" style={{ gap: 6, marginBottom: 6 }}>
                <span className="badge plain">{L.type(item.type)}</span>
                {item.type === 'alert' && item.severity !== 'info' && <span className={`badge plain ${item.severity}`}>{L.severity(item.severity)}</span>}
              </div>
              <div className="p-title">{t.title || 'Title'}</div>
              <div className="small muted" style={{ marginTop: 4 }}>
                {t.summary || 'Short summary'}
              </div>
              {isShort
                ? t.frames.filter((f) => f.trim()).map((f, i) => (
                    <div className="p-sec" key={i}>
                      {f}
                    </div>
                  ))
                : t.sections.map((s, i) => (
                    <div className={`p-sec ${s.tone}`} key={i}>
                      <b>{s.heading || 'Heading'}</b>
                      {s.body && <div style={{ whiteSpace: 'pre-wrap' }}>{s.body}</div>}
                      {s.bullets.some((b) => b.trim()) && (
                        <ul>
                          {s.bullets.filter((b) => b.trim()).map((b, j) => (
                            <li key={j}>{b}</li>
                          ))}
                        </ul>
                      )}
                    </div>
                  ))}
            </div>
          </div>
        </aside>
      </div>

      {confirm === 'withdraw' && (
        <Confirm
          title="Withdraw this item?"
          body="It disappears from the app for everyone, including on screens people have open. You can publish it again later."
          confirmLabel="Withdraw"
          danger
          onClose={() => setConfirm(null)}
          onConfirm={async () => {
            const r = await api.withdraw(item.id);
            setItem(r);
            setDirty(false);
            toast('Withdrawn from the app.');
          }}
        />
      )}
      {confirm === 'delete' && (
        <Confirm
          title="Delete this item for good?"
          body="This can't be undone. The audit log keeps a copy of what it said."
          confirmLabel="Delete"
          danger
          onClose={() => setConfirm(null)}
          onConfirm={async () => {
            await api.deleteContent(item.id);
            setDirty(false);
            toast('Deleted.');
            go('/content');
          }}
        />
      )}
    </>
  );
}
