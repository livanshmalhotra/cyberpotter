// Shapes returned by the API (backend/src/modules/admin and content).

export type Permission =
  | 'analytics.read'
  | 'content.read'
  | 'content.write'
  | 'users.read'
  | 'users.manage'
  | 'admins.manage'
  | 'audit.read';

export interface Me {
  id: string;
  email: string;
  name: string;
  role: string;
  roleLabel: string;
  permissions: Permission[];
}

export type LoginStage = 'change_password' | 'setup_2fa' | 'verify_2fa';

export interface LoginStep {
  ticket: string;
  next: LoginStage;
  email: string;
  setup?: { secret: string; otpauthUri: string };
}

export interface SessionResult {
  token: string;
  expiresAt: string;
  admin: Me;
}

export interface IdLabel {
  id: string;
  label: string;
}

export interface Meta {
  categories: { id: string; name: string }[];
  contentTypes: IdLabel[];
  severities: IdLabel[];
  userTypes: IdLabel[];
  ageBands: IdLabel[];
  languages: string[];
  roles: IdLabel[];
  events: string[];
  /** Development only: staff sign in with just email and password. */
  easyLogin?: boolean;
}

export interface Audience {
  all: boolean;
  userTypes: string[];
  ageBands: string[];
}

export type Tone = 'normal' | 'caution' | 'action';

export interface Section {
  heading: string;
  body?: string | null;
  bullets: string[];
  tone: Tone;
}

export interface ItemText {
  title: string;
  summary: string;
  sections: Section[];
  frames: string[];
}

export type ContentStatus = 'draft' | 'scheduled' | 'published' | 'withdrawn';

export interface ContentItem {
  id: string;
  type: string;
  categoryId: string;
  severity: string;
  audience: Audience;
  keywords: string[];
  requiresLogin: boolean;
  status: ContentStatus;
  publishAt: string | null;
  readMinutes: number;
  relatedId: string | null;
  updatedAt: string;
  text: Record<string, ItemText>;
  live?: boolean;
}

export interface ContentSummary {
  id: string;
  type: string;
  categoryId: string;
  severity: string;
  status: ContentStatus;
  live: boolean;
  publishAt: string | null;
  audience: Audience;
  languages: string[];
  title: string;
  summary: string;
  requiresLogin: boolean;
  updatedAt: string;
}

export interface Paged<T> {
  total: number;
  page: number;
  pageSize: number;
  items: T[];
}

export interface AppUser {
  id: string;
  name: string;
  phoneMasked: string;
  userType: string | null;
  ageBand: string | null;
  minor: boolean;
  guardianConsent: string;
  language: string | null;
  seniorMode: boolean;
  institute: { category: string; name: string; city: string | null } | null;
  status: 'active' | 'suspended' | 'deleted';
  createdAt: string;
  lastActiveAt: string | null;
}

export interface StaffMember extends Me {
  status: 'active' | 'disabled';
  twoStepOn: boolean;
  mustChangePassword: boolean;
  lastLoginAt: string | null;
  createdAt: string;
}

export interface AuditRow {
  id: string;
  adminEmail: string;
  action: string;
  targetType: string | null;
  targetId: string | null;
  before: unknown;
  after: unknown;
  createdAt: string;
}

export interface KeyCount {
  key: string;
  count: number;
}

export interface DailyRow {
  date: string;
  active: number;
  newUsers: number;
  opens: number;
  views: number;
  searches: number;
  chatbot: number;
}

export interface Analytics {
  generatedAt: string;
  timezone: string;
  range: { days: number; from: string; to: string };
  totals: {
    users: number;
    suspendedUsers: number;
    deletedUsers: number;
    newUsers: number;
    activeToday: number;
    active7d: number;
    activeInRange: number;
    appOpens: number;
    contentViews: number;
    shortViews: number;
    searches: number;
    chatbotMessages: number;
    helplineTaps: number;
    reportGuides: number;
    expertRequests: number;
    shares: number;
  };
  daily: DailyRow[];
  topContent: { id: string; title: string; type: string | null; views: number }[];
  topSearches: { query: string; count: number; noResults: number }[];
  helplines: { helpline: string; taps: number }[];
  users: {
    byType: KeyCount[];
    byAge: KeyCount[];
    byInstituteCategory: KeyCount[];
    topInstitutes: { name: string; category: string; count: number }[];
    minInstituteGroup: number;
  };
  devices: KeyCount[];
  content: {
    live: number;
    scheduled: number;
    draft: number;
    withdrawn: number;
    total: number;
  };
}
