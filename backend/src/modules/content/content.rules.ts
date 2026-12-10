import { HttpStatus } from '@nestjs/common';
import type { Content, Prisma } from '@prisma/client';
import {
  AGE_BANDS,
  CATEGORIES,
  CONTENT_TYPES,
  LANGUAGES,
  SECTION_TONES,
  SEVERITIES,
  USER_TYPES,
} from '../../common/enums';
import { ApiError } from '../../common/errors';

/**
 * The content rules, shared with the app (lib/models/content.dart):
 * - drafts and withdrawn items are never public; scheduled items go live at
 *   publish_at on their own;
 * - an item is for "All users" or names user types and/or age bands; when
 *   both are named, both must match; guests only see "All users";
 * - an empty audience is invalid and never shown.
 */

export interface ContentSection {
  heading: string;
  body?: string | null;
  bullets: string[];
  tone: (typeof SECTION_TONES)[number];
}

export interface ItemText {
  title: string;
  summary: string;
  sections: ContentSection[];
  frames: string[];
}

export interface Audience {
  all: boolean;
  userTypes: string[];
  ageBands: string[];
}

/** The JSON shape the app and the admin panel both use. */
export interface ContentJson {
  id: string;
  type: string;
  categoryId: string;
  severity: string;
  audience: Audience;
  keywords: string[];
  requiresLogin: boolean;
  status: string;
  publishAt: string | null;
  readMinutes: number;
  relatedId: string | null;
  updatedAt: string;
  text: Record<string, ItemText>;
}

export interface Viewer {
  userType: string | null;
  ageBand: string | null;
}

export const GUEST: Viewer = { userType: null, ageBand: null };

export function isLive(
  c: Pick<Content, 'status' | 'publishAt'>,
  now: Date,
): boolean {
  return (
    c.status === 'published' ||
    (c.status === 'scheduled' && c.publishAt != null && c.publishAt <= now)
  );
}

export function audienceMatches(
  c: Pick<Content, 'audienceAll' | 'userTypes' | 'ageBands'>,
  v: Viewer,
): boolean {
  if (c.audienceAll) return true;
  if (!c.userTypes.length && !c.ageBands.length) return false;
  if (
    c.userTypes.length &&
    (v.userType == null || !c.userTypes.includes(v.userType))
  )
    return false;
  if (
    c.ageBands.length &&
    (v.ageBand == null || !c.ageBands.includes(v.ageBand))
  )
    return false;
  return true;
}

export function toJson(c: Content): ContentJson {
  return {
    id: c.id,
    type: c.type,
    categoryId: c.categoryId,
    severity: c.severity,
    audience: {
      all: c.audienceAll,
      userTypes: c.userTypes,
      ageBands: c.ageBands,
    },
    keywords: c.keywords,
    requiresLogin: c.requiresLogin,
    status: c.status,
    publishAt: c.publishAt?.toISOString() ?? null,
    readMinutes: c.readMinutes,
    relatedId: c.relatedId,
    updatedAt: c.updatedAt.toISOString(),
    text: c.text as unknown as Record<string, ItemText>,
  };
}

// ── Checking what staff send ───────────────────────────────────────────────

/** A string value, or the fallback for anything else. */
const asText = (v: unknown, fallback = ''): string =>
  typeof v === 'string' ? v : fallback;

const isObj = (v: unknown): v is Record<string, unknown> =>
  typeof v === 'object' && v !== null && !Array.isArray(v);

class Problems {
  readonly fields: Record<string, string> = {};
  add(field: string, message: string) {
    this.fields[field] ??= message;
  }
  str(
    v: unknown,
    field: string,
    label: string,
    max: number,
    required = true,
  ): string | null {
    if (v == null || (typeof v === 'string' && !v.trim())) {
      if (required) this.add(field, `Add ${label}.`);
      return null;
    }
    if (typeof v !== 'string') {
      this.add(field, `${label} must be text.`);
      return null;
    }
    const s = v.trim();
    if (s.length > max)
      this.add(field, `Keep ${label} under ${max} characters.`);
    return s;
  }
  strList(
    v: unknown,
    field: string,
    label: string,
    maxItems: number,
    maxLen: number,
  ) {
    if (v == null) return [];
    if (!Array.isArray(v)) {
      this.add(field, `${label} must be a list.`);
      return [];
    }
    if (v.length > maxItems)
      this.add(field, `Use at most ${maxItems} ${label}.`);
    const out: string[] = [];
    v.forEach((x, i) => {
      const s = this.str(x, `${field}[${i}]`, label, maxLen, false);
      if (s) out.push(s);
    });
    return out;
  }
}

export interface ContentInput {
  id?: unknown;
  type?: unknown;
  categoryId?: unknown;
  severity?: unknown;
  audience?: unknown;
  keywords?: unknown;
  requiresLogin?: unknown;
  status?: unknown;
  publishAt?: unknown;
  readMinutes?: unknown;
  relatedId?: unknown;
  text?: unknown;
}

export type ContentData = Omit<
  Prisma.ContentUncheckedCreateInput,
  'id' | 'createdAt' | 'updatedAt' | 'createdBy' | 'updatedBy'
>;

/**
 * Checks a whole item and returns what to store. Every problem is reported
 * at once, keyed by field, in words staff can act on.
 */
export function checkContent(input: ContentInput, now: Date): ContentData {
  const p = new Problems();
  const type = asText(input.type);
  if (!(CONTENT_TYPES as readonly string[]).includes(type))
    p.add('type', 'Choose a type.');
  const categoryId = asText(input.categoryId);
  if (!CATEGORIES.some((c) => c.id === categoryId))
    p.add('categoryId', 'Choose a topic.');
  const severity = asText(input.severity, 'info');
  if (!(SEVERITIES as readonly string[]).includes(severity))
    p.add('severity', 'Choose a severity.');

  // Audience
  let audience: Audience = { all: true, userTypes: [], ageBands: [] };
  if (!isObj(input.audience)) p.add('audience', 'Choose an audience.');
  else {
    const a = input.audience;
    const userTypes = Array.isArray(a.userTypes) ? a.userTypes.map(String) : [];
    const ageBands = Array.isArray(a.ageBands) ? a.ageBands.map(String) : [];
    if (userTypes.some((t) => !(USER_TYPES as readonly string[]).includes(t)))
      p.add('audience', 'Unknown user type in the audience.');
    if (ageBands.some((b) => !(AGE_BANDS as readonly string[]).includes(b)))
      p.add('audience', 'Unknown age group in the audience.');
    audience = {
      all: a.all === true,
      userTypes: a.all === true ? [] : [...new Set(userTypes)],
      ageBands: a.all === true ? [] : [...new Set(ageBands)],
    };
    if (
      !audience.all &&
      !audience.userTypes.length &&
      !audience.ageBands.length
    )
      p.add(
        'audience',
        'Choose who this is for, or choose "All users". Content with no audience is never shown.',
      );
  }

  const keywords = p
    .strList(input.keywords, 'keywords', 'keywords', 40, 60)
    .map((k) => k.toLowerCase());

  if (input.requiresLogin != null && typeof input.requiresLogin !== 'boolean')
    p.add('requiresLogin', 'Choose yes or no.');
  const readMinutes = input.readMinutes == null ? 2 : Number(input.readMinutes);
  if (!Number.isInteger(readMinutes) || readMinutes < 1 || readMinutes > 60)
    p.add('readMinutes', 'Reading time must be 1 to 60 minutes.');
  const relatedId = p.str(
    input.relatedId,
    'relatedId',
    'the linked guide',
    64,
    false,
  );

  // Status and schedule
  const status = asText(input.status, 'draft');
  let publishAt: Date | null = null;
  if (!['draft', 'published', 'scheduled', 'withdrawn'].includes(status))
    p.add('status', 'Choose draft, publish now or schedule.');
  if (input.publishAt != null && input.publishAt !== '') {
    publishAt = new Date(asText(input.publishAt));
    if (Number.isNaN(publishAt.getTime())) {
      p.add('publishAt', 'Choose a valid date and time.');
      publishAt = null;
    }
  }
  if (status === 'scheduled') {
    if (!publishAt) p.add('publishAt', 'Choose when to publish.');
    else if (publishAt <= now)
      p.add('publishAt', 'Choose a time in the future, or publish now.');
  }
  if (status === 'published') publishAt ??= now;

  // Text per language. English is the fallback, so it's required.
  const text: Record<string, ItemText> = {};
  if (!isObj(input.text) || !isObj(input.text.en))
    p.add(
      'text.en.title',
      'Add the English text. Other languages fall back to it.',
    );
  if (isObj(input.text)) {
    for (const [lang, raw] of Object.entries(input.text)) {
      if (!(LANGUAGES as readonly string[]).includes(lang)) {
        p.add(`text.${lang}`, `Unknown language "${lang}".`);
        continue;
      }
      if (!isObj(raw)) continue;
      const f = `text.${lang}`;
      const title = p.str(raw.title, `${f}.title`, 'a title', 140) ?? '';
      const summary =
        p.str(raw.summary, `${f}.summary`, 'a short summary', 400) ?? '';
      const sections: ContentSection[] = [];
      if (raw.sections != null && !Array.isArray(raw.sections))
        p.add(`${f}.sections`, 'Sections must be a list.');
      const rawSections = Array.isArray(raw.sections) ? raw.sections : [];
      if (rawSections.length > 20)
        p.add(`${f}.sections`, 'Use at most 20 sections.');
      rawSections.forEach((s: unknown, i: number) => {
        const sf = `${f}.sections[${i}]`;
        if (!isObj(s)) return p.add(sf, 'Each section needs a heading.');
        const heading =
          p.str(s.heading, `${sf}.heading`, 'a section heading', 120) ?? '';
        const body = p.str(
          s.body,
          `${sf}.body`,
          'the section text',
          5000,
          false,
        );
        const bullets = p.strList(
          s.bullets,
          `${sf}.bullets`,
          'points',
          30,
          600,
        );
        const tone = asText(s.tone, 'normal');
        if (!(SECTION_TONES as readonly string[]).includes(tone))
          p.add(`${sf}.tone`, 'Choose a section style.');
        if (!body && !bullets.length)
          p.add(
            `${sf}.body`,
            'Add some text or points to this section, or remove it.',
          );
        sections.push({
          heading,
          ...(body ? { body } : {}),
          bullets,
          tone: tone as ContentSection['tone'],
        });
      });
      const frames = p.strList(
        raw.frames,
        `${f}.frames`,
        'caption frames',
        20,
        300,
      );
      text[lang] = { title, summary, sections, frames };
    }
    if (type === 'short' && !text.en?.frames.length)
      p.add(
        'text.en.frames',
        'A Cyber Short needs at least one caption frame.',
      );
    if (type !== 'short' && text.en && !text.en.sections.length)
      p.add('text.en.sections', 'Add at least one section of text.');
  }

  const fields = Object.keys(p.fields);
  if (fields.length)
    throw new ApiError(
      HttpStatus.BAD_REQUEST,
      'VALIDATION',
      p.fields[fields[0]],
      { fields: p.fields },
    );

  return {
    type,
    categoryId,
    severity,
    audienceAll: audience.all,
    userTypes: audience.userTypes,
    ageBands: audience.ageBands,
    keywords,
    requiresLogin: input.requiresLogin === true,
    status,
    publishAt,
    readMinutes,
    relatedId,
    text: text as unknown as Prisma.InputJsonValue,
  };
}
