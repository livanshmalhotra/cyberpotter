import { HttpStatus, Injectable } from '@nestjs/common';
import type { Content, Prisma } from '@prisma/client';
import { randomBytes } from 'node:crypto';
import { Clock } from '../../common/clock';
import { ApiError } from '../../common/errors';
import { PrismaService } from '../../common/prisma.service';
import type { AuthAdmin } from '../admin/admin.guard';
import { AuditService } from '../admin/audit.service';
import {
  audienceMatches,
  checkContent,
  type ContentInput,
  type ContentJson,
  GUEST,
  isLive,
  type ItemText,
  toJson,
  type Viewer,
} from './content.rules';

const notFound = () =>
  new ApiError(
    HttpStatus.NOT_FOUND,
    'NOT_FOUND',
    "That content doesn't exist.",
  );

const PREFIX: Record<string, string> = {
  alert: 'a',
  tip: 't',
  short: 's',
  article: 'r',
  guide: 'g',
};

/** What the content looks like in lists: enough to find and manage it. */
export function summaryOf(c: Content, now: Date) {
  const text = c.text as unknown as Record<string, ItemText>;
  return {
    id: c.id,
    type: c.type,
    categoryId: c.categoryId,
    severity: c.severity,
    status: c.status,
    live: isLive(c, now),
    publishAt: c.publishAt?.toISOString() ?? null,
    audience: {
      all: c.audienceAll,
      userTypes: c.userTypes,
      ageBands: c.ageBands,
    },
    languages: Object.keys(text),
    title: text.en?.title ?? Object.values(text)[0]?.title ?? c.id,
    summary: text.en?.summary ?? '',
    requiresLogin: c.requiresLogin,
    updatedAt: c.updatedAt.toISOString(),
  };
}

@Injectable()
export class ContentService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  // ── App ──────────────────────────────────────────────────────────────────

  /**
   * Live content for this viewer, newest first. The server applies the same
   * targeting as the app, so a viewer is never sent content not meant for
   * them. Guests get only the title and summary of sign-in-only items.
   */
  async feed(userId: string | null): Promise<{ items: ContentJson[] }> {
    const now = this.clock.now();
    let viewer: Viewer = GUEST;
    if (userId) {
      const u = await this.prisma.user.findUnique({
        where: { id: userId },
        select: { userType: true, ageBand: true },
      });
      if (u) viewer = { userType: u.userType, ageBand: u.ageBand };
    }
    const rows = await this.prisma.content.findMany({
      where: {
        OR: [
          { status: 'published' },
          { status: 'scheduled', publishAt: { lte: now } },
        ],
      },
      orderBy: [{ updatedAt: 'desc' }, { id: 'asc' }],
    });
    const items = rows
      .filter((c) => audienceMatches(c, viewer))
      .map((c) => {
        const json = toJson(c);
        // The app treats an item that has gone live on schedule as published.
        json.status = 'published';
        if (c.requiresLogin && !userId) {
          json.text = Object.fromEntries(
            Object.entries(json.text).map(([lang, t]) => [
              lang,
              { title: t.title, summary: t.summary, sections: [], frames: [] },
            ]),
          );
        }
        return json;
      });
    return { items };
  }

  // ── Admin ────────────────────────────────────────────────────────────────

  async list(q: {
    type?: string;
    status?: string;
    categoryId?: string;
    q?: string;
  }) {
    const now = this.clock.now();
    const where: Prisma.ContentWhereInput = {
      ...(q.type ? { type: q.type } : {}),
      ...(q.categoryId ? { categoryId: q.categoryId } : {}),
    };
    if (q.status === 'live')
      where.OR = [
        { status: 'published' },
        { status: 'scheduled', publishAt: { lte: now } },
      ];
    else if (q.status === 'scheduled')
      Object.assign(where, { status: 'scheduled', publishAt: { gt: now } });
    else if (q.status) where.status = q.status;

    const rows = await this.prisma.content.findMany({
      where,
      orderBy: [{ updatedAt: 'desc' }, { id: 'asc' }],
    });
    let items = rows.map((c) => summaryOf(c, now));
    if (q.q) {
      const needle = q.q.toLowerCase();
      items = items.filter(
        (i) =>
          i.title.toLowerCase().includes(needle) ||
          i.id.toLowerCase().includes(needle) ||
          i.summary.toLowerCase().includes(needle),
      );
    }
    return { items };
  }

  async get(id: string) {
    const c = await this.prisma.content.findUnique({ where: { id } });
    if (!c) throw notFound();
    return { ...toJson(c), live: isLive(c, this.clock.now()) };
  }

  async create(who: AuthAdmin, input: ContentInput) {
    const now = this.clock.now();
    const data = checkContent(input, now);
    const id = `${PREFIX[data.type]}_${randomBytes(5).toString('hex')}`;
    const [row] = await this.prisma.$transaction([
      this.prisma.content.create({
        data: {
          ...data,
          id,
          createdAt: now,
          updatedAt: now,
          createdBy: who.adminId,
          updatedBy: who.adminId,
        },
      }),
      this.audit.entry(who, {
        action: `content.create`,
        targetType: 'content',
        targetId: id,
        after: { ...data, id },
      }),
    ]);
    return this.get(row.id);
  }

  async update(who: AuthAdmin, id: string, input: ContentInput) {
    const before = await this.prisma.content.findUnique({ where: { id } });
    if (!before) throw notFound();
    const now = this.clock.now();
    const data = checkContent(input, now);
    await this.prisma.$transaction([
      this.prisma.content.update({
        where: { id },
        data: { ...data, updatedAt: now, updatedBy: who.adminId },
      }),
      this.audit.entry(who, {
        action: 'content.update',
        targetType: 'content',
        targetId: id,
        before: toJson(before),
        after: data,
      }),
    ]);
    return this.get(id);
  }

  /** Publish now, schedule, withdraw or move back to drafts. */
  async setStatus(
    who: AuthAdmin,
    id: string,
    action: 'publish' | 'withdraw' | 'draft',
    at?: string,
  ) {
    const before = await this.prisma.content.findUnique({ where: { id } });
    if (!before) throw notFound();
    const now = this.clock.now();
    let status: string;
    let publishAt: Date | null = before.publishAt;
    if (action === 'publish') {
      const when = at ? new Date(at) : null;
      if (when && Number.isNaN(when.getTime()))
        throw new ApiError(
          HttpStatus.BAD_REQUEST,
          'VALIDATION',
          'Choose a valid date and time.',
        );
      if (when && when > now) {
        status = 'scheduled';
        publishAt = when;
      } else {
        status = 'published';
        publishAt = now;
      }
    } else status = action === 'withdraw' ? 'withdrawn' : 'draft';

    await this.prisma.$transaction([
      this.prisma.content.update({
        where: { id },
        data: { status, publishAt, updatedAt: now, updatedBy: who.adminId },
      }),
      this.audit.entry(who, {
        action: `content.${status === 'scheduled' ? 'schedule' : action}`,
        targetType: 'content',
        targetId: id,
        before: { status: before.status, publishAt: before.publishAt },
        after: { status, publishAt },
      }),
    ]);
    return this.get(id);
  }

  /** Only drafts and withdrawn items can be deleted, so nothing live vanishes by accident. */
  async remove(who: AuthAdmin, id: string) {
    const before = await this.prisma.content.findUnique({ where: { id } });
    if (!before) throw notFound();
    if (before.status !== 'draft' && before.status !== 'withdrawn')
      throw new ApiError(
        HttpStatus.CONFLICT,
        'CONTENT_LIVE',
        'Withdraw this item before deleting it.',
      );
    await this.prisma.$transaction([
      this.prisma.content.delete({ where: { id } }),
      this.audit.entry(who, {
        action: 'content.delete',
        targetType: 'content',
        targetId: id,
        before: toJson(before),
      }),
    ]);
  }

  async counts() {
    const now = this.clock.now();
    const rows = await this.prisma.content.findMany({
      select: { status: true, publishAt: true },
    });
    const live = rows.filter((r) => isLive(r, now)).length;
    return {
      live,
      scheduled: rows.filter((r) => r.status === 'scheduled' && !isLive(r, now))
        .length,
      draft: rows.filter((r) => r.status === 'draft').length,
      withdrawn: rows.filter((r) => r.status === 'withdrawn').length,
      total: rows.length,
    };
  }
}
