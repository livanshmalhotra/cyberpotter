import type {
  Analytics,
  AppUser,
  AuditRow,
  ContentItem,
  ContentSummary,
  LoginStep,
  Me,
  Meta,
  Paged,
  SessionResult,
  StaffMember,
} from './types';

/**
 * Talks to the API on the same origin (/v1). In development Vite passes /v1
 * on to the API on port 3000. The staff token is kept in sessionStorage, so
 * closing the browser signs out; the server also ends it after 12 hours.
 */
const TOKEN_KEY = 'cp_admin_token';

export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
    readonly fields: Record<string, string> = {},
  ) {
    super(message);
  }
}

export const session = {
  get(): string | null {
    try {
      return sessionStorage.getItem(TOKEN_KEY);
    } catch {
      return null;
    }
  },
  set(token: string) {
    try {
      sessionStorage.setItem(TOKEN_KEY, token);
    } catch {
      /* private mode: the session lasts for this page only */
    }
  },
  clear() {
    try {
      sessionStorage.removeItem(TOKEN_KEY);
    } catch {
      /* ignore */
    }
  },
};

/** Called when the server says the session is no longer valid. */
let onSignedOut: () => void = () => undefined;
export function setSignedOutHandler(fn: () => void) {
  onSignedOut = fn;
}

type Query = Record<string, string | number | undefined | null>;

function qs(q?: Query): string {
  if (!q) return '';
  const p = new URLSearchParams();
  for (const [k, v] of Object.entries(q))
    if (v !== undefined && v !== null && v !== '') p.set(k, String(v));
  const s = p.toString();
  return s ? `?${s}` : '';
}

async function request<T>(
  method: string,
  path: string,
  body?: unknown,
  query?: Query,
): Promise<T> {
  const headers: Record<string, string> = { Accept: 'application/json' };
  const token = session.get();
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers['Content-Type'] = 'application/json';

  let res: Response;
  try {
    res = await fetch(`/v1${path}${qs(query)}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch {
    throw new ApiError(
      0,
      'NETWORK',
      "Can't reach the server. Check your connection and try again.",
    );
  }

  if (res.status === 204) return undefined as T;
  const data: unknown = await res.json().catch(() => null);
  if (!res.ok) {
    const err = (data as { error?: { code?: string; message?: string; fields?: Record<string, string> } } | null)?.error;
    const e = new ApiError(
      res.status,
      err?.code ?? 'HTTP_' + res.status,
      err?.message ?? 'Something went wrong. Please try again.',
      err?.fields ?? {},
    );
    if (res.status === 401 && token && path !== '/admin/auth/logout') {
      session.clear();
      onSignedOut();
    }
    throw e;
  }
  return data as T;
}

const get = <T>(path: string, query?: Query) =>
  request<T>('GET', path, undefined, query);
const post = <T>(path: string, body?: unknown) =>
  request<T>('POST', path, body ?? {});

export const api = {
  // Sign-in
  login: (email: string, password: string) =>
    post<LoginStep | SessionResult>('/admin/auth/login', { email, password, client: 'web' }),
  setPassword: (ticket: string, newPassword: string) =>
    post<LoginStep>('/admin/auth/password', { ticket, newPassword }),
  verifyCode: (ticket: string, code: string) =>
    post<SessionResult>('/admin/auth/2fa', { ticket, code }),
  logout: () => post<void>('/admin/auth/logout'),
  me: () => get<Me>('/admin/me'),
  changeOwnPassword: (currentPassword: string, newPassword: string) =>
    post<void>('/admin/me/password', { currentPassword, newPassword }),

  meta: () => get<Meta>('/admin/meta'),
  analytics: (days: number) => get<Analytics>('/admin/analytics', { days }),

  // Content
  contentList: (q: { type?: string; status?: string; categoryId?: string; q?: string }) =>
    get<{ items: ContentSummary[] }>('/admin/content', q),
  content: (id: string) =>
    get<ContentItem>(`/admin/content/${encodeURIComponent(id)}`),
  createContent: (body: Partial<ContentItem>) =>
    post<ContentItem>('/admin/content', body),
  updateContent: (id: string, body: Partial<ContentItem>) =>
    request<ContentItem>('PUT', `/admin/content/${encodeURIComponent(id)}`, body),
  publish: (id: string, at?: string) =>
    post<ContentItem>(`/admin/content/${encodeURIComponent(id)}/publish`, at ? { at } : {}),
  withdraw: (id: string) =>
    post<ContentItem>(`/admin/content/${encodeURIComponent(id)}/withdraw`),
  toDraft: (id: string) =>
    post<ContentItem>(`/admin/content/${encodeURIComponent(id)}/draft`),
  deleteContent: (id: string) =>
    request<void>('DELETE', `/admin/content/${encodeURIComponent(id)}`),

  // App users
  users: (q: { q?: string; userType?: string; ageBand?: string; status?: string; page?: number }) =>
    get<Paged<AppUser>>('/admin/users', q),
  suspendUser: (id: string) => post<void>(`/admin/users/${id}/suspend`),
  reactivateUser: (id: string) => post<void>(`/admin/users/${id}/reactivate`),
  deleteUser: (id: string) => request<void>('DELETE', `/admin/users/${id}`),

  // Staff
  staff: () => get<{ items: StaffMember[] }>('/admin/admins'),
  createStaff: (body: { email: string; name: string; role: string; password?: string }) =>
    post<{ admin: StaffMember; temporaryPassword: string }>('/admin/admins', body),
  updateStaff: (id: string, body: { name?: string; role?: string; status?: string }) =>
    request<StaffMember>('PATCH', `/admin/admins/${id}`, body),
  resetStaffPassword: (id: string, password?: string) =>
    post<{ temporaryPassword: string }>(`/admin/admins/${id}/reset-password`, password ? { password } : {}),
  resetStaffTwoStep: (id: string) => post<void>(`/admin/admins/${id}/reset-2fa`),

  audit: (q: { page?: number; action?: string; targetType?: string; targetId?: string; adminEmail?: string }) =>
    get<Paged<AuditRow>>('/admin/audit', q),
};
