import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Clock } from '../../common/clock';
import { PrismaService } from '../../common/prisma.service';
import { ContentService } from '../content/content.service';
import type { ItemText } from '../content/content.rules';

/** India Standard Time, so "today" matches the people using the app. */
const TZ = 'Asia/Kolkata';
const IST_OFFSET_MS = 5.5 * 3600_000;
/** Institutes with fewer users than this are not named, so no child can be singled out. */
const MIN_INSTITUTE_GROUP = 3;

const istDate = (t: number) =>
  new Date(t + IST_OFFSET_MS).toISOString().slice(0, 10);

/** Start of the IST day `daysBack` days before now, as a UTC instant. */
function istDayStart(nowMs: number, daysBack: number): Date {
  const midnightIst = Date.parse(`${istDate(nowMs)}T00:00:00Z`);
  return new Date(midnightIst - IST_OFFSET_MS - daysBack * 86_400_000);
}

const day = (col: Prisma.Sql) =>
  Prisma.sql`to_char((${col} AT TIME ZONE 'UTC') AT TIME ZONE ${TZ}, 'YYYY-MM-DD')`;

@Injectable()
export class AnalyticsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly content: ContentService,
    private readonly clock: Clock,
  ) {}

  async summary(days: number) {
    const nowMs = this.clock.now().getTime();
    const from = istDayStart(nowMs, days - 1);
    const from7 = istDayStart(nowMs, 6);
    const today = istDayStart(nowMs, 0);
    const actor = Prisma.sql`coalesce(device_id::text, user_id::text)`;

    const [
      activeDaily,
      eventDaily,
      newUsersDaily,
      eventTotals,
      activeRange,
      active7,
      activeToday,
      topContentRows,
      topSearches,
      helplines,
      usersByType,
      usersByAge,
      usersByStatus,
      institutesByCategory,
      topInstitutes,
      devicesByPlatform,
      contentCounts,
      registrationsInRange,
    ] = await Promise.all([
      this.prisma.$queryRaw<{ d: string; n: number }[]>`
        SELECT ${day(Prisma.sql`at`)} AS d, count(DISTINCT ${actor})::int AS n
        FROM events WHERE at >= ${from} AND (device_id IS NOT NULL OR user_id IS NOT NULL)
        GROUP BY 1`,
      this.prisma.$queryRaw<{ d: string; name: string; n: number }[]>`
        SELECT ${day(Prisma.sql`at`)} AS d, name, count(*)::int AS n
        FROM events WHERE at >= ${from} GROUP BY 1, 2`,
      this.prisma.$queryRaw<{ d: string; n: number }[]>`
        SELECT ${day(Prisma.sql`created_at`)} AS d, count(*)::int AS n
        FROM users WHERE created_at >= ${from} GROUP BY 1`,
      this.prisma.$queryRaw<{ name: string; n: number }[]>`
        SELECT name, count(*)::int AS n FROM events WHERE at >= ${from} GROUP BY 1`,
      this.prisma.$queryRaw<{ n: number }[]>`
        SELECT count(DISTINCT ${actor})::int AS n FROM events WHERE at >= ${from}`,
      this.prisma.$queryRaw<{ n: number }[]>`
        SELECT count(DISTINCT ${actor})::int AS n FROM events WHERE at >= ${from7}`,
      this.prisma.$queryRaw<{ n: number }[]>`
        SELECT count(DISTINCT ${actor})::int AS n FROM events WHERE at >= ${today}`,
      this.prisma.$queryRaw<{ id: string; n: number }[]>`
        SELECT item_id AS id, count(*)::int AS n FROM events
        WHERE name = 'content_view' AND at >= ${from} AND item_id IS NOT NULL
        GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 10`,
      this.prisma.$queryRaw<{ query: string; n: number; none: number }[]>`
        SELECT lower(props->>'query') AS query, count(*)::int AS n,
               (count(*) FILTER (WHERE props->>'results' = '0'))::int AS none
        FROM events WHERE name = 'search' AND at >= ${from} AND props->>'query' IS NOT NULL
        GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 15`,
      this.prisma.$queryRaw<{ helpline: string; n: number }[]>`
        SELECT props->>'helpline' AS helpline, count(*)::int AS n FROM events
        WHERE name = 'helpline_tap' AND at >= ${from} AND props->>'helpline' IS NOT NULL
        GROUP BY 1 ORDER BY 2 DESC LIMIT 10`,
      this.prisma.user.groupBy({
        by: ['userType'],
        where: { status: 'active' },
        _count: { _all: true },
      }),
      this.prisma.user.groupBy({
        by: ['ageBand'],
        where: { status: 'active' },
        _count: { _all: true },
      }),
      this.prisma.user.groupBy({ by: ['status'], _count: { _all: true } }),
      this.prisma.userInstitute.groupBy({
        by: ['category'],
        where: { user: { status: 'active' } },
        _count: { _all: true },
      }),
      this.prisma.userInstitute.groupBy({
        by: ['name', 'category'],
        where: { user: { status: 'active' } },
        _count: { _all: true },
        having: { name: { _count: { gte: MIN_INSTITUTE_GROUP } } },
        orderBy: { _count: { name: 'desc' } },
        take: 10,
      }),
      this.prisma.device.groupBy({ by: ['platform'], _count: { _all: true } }),
      this.content.counts(),
      this.prisma.user.count({ where: { createdAt: { gte: from } } }),
    ]);

    // One row per day, oldest first, zeros where nothing happened.
    const dates = Array.from({ length: days }, (_, i) =>
      istDate(nowMs - (days - 1 - i) * 86_400_000),
    );
    const by = <T extends { d: string }>(rows: T[], pick: (r: T) => number) => {
      const m = new Map<string, number>();
      for (const r of rows) m.set(r.d, (m.get(r.d) ?? 0) + pick(r));
      return m;
    };
    const activeMap = by(activeDaily, (r) => r.n);
    const usersMap = by(newUsersDaily, (r) => r.n);
    const eventMap = (name: string) =>
      by(
        eventDaily.filter((r) => r.name === name),
        (r) => r.n,
      );
    const views = eventMap('content_view');
    const searches = eventMap('search');
    const chats = eventMap('chatbot_message');
    const opens = eventMap('app_open');
    const daily = dates.map((d) => ({
      date: d,
      active: activeMap.get(d) ?? 0,
      newUsers: usersMap.get(d) ?? 0,
      opens: opens.get(d) ?? 0,
      views: views.get(d) ?? 0,
      searches: searches.get(d) ?? 0,
      chatbot: chats.get(d) ?? 0,
    }));

    const totals = Object.fromEntries(eventTotals.map((r) => [r.name, r.n]));
    const titles = topContentRows.length
      ? await this.prisma.content.findMany({
          where: { id: { in: topContentRows.map((r) => r.id) } },
          select: { id: true, type: true, text: true },
        })
      : [];
    const titleOf = new Map(
      titles.map((c) => {
        const text = c.text as unknown as Record<string, ItemText>;
        return [c.id, { title: text.en?.title ?? c.id, type: c.type }];
      }),
    );
    const statusCount = Object.fromEntries(
      usersByStatus.map((r) => [r.status, r._count._all]),
    );

    return {
      generatedAt: new Date(nowMs).toISOString(),
      timezone: TZ,
      range: { days, from: dates[0], to: dates[dates.length - 1] },
      totals: {
        users: statusCount.active ?? 0,
        suspendedUsers: statusCount.suspended ?? 0,
        deletedUsers: statusCount.deleted ?? 0,
        newUsers: registrationsInRange,
        activeToday: activeToday[0]?.n ?? 0,
        active7d: active7[0]?.n ?? 0,
        activeInRange: activeRange[0]?.n ?? 0,
        appOpens: totals.app_open ?? 0,
        contentViews: totals.content_view ?? 0,
        shortViews: totals.short_view ?? 0,
        searches: totals.search ?? 0,
        chatbotMessages: totals.chatbot_message ?? 0,
        helplineTaps: totals.helpline_tap ?? 0,
        reportGuides: totals.report_guide ?? 0,
        expertRequests: totals.expert_request ?? 0,
        shares: totals.share ?? 0,
      },
      daily,
      topContent: topContentRows.map((r) => ({
        id: r.id,
        title: titleOf.get(r.id)?.title ?? `${r.id} (deleted)`,
        type: titleOf.get(r.id)?.type ?? null,
        views: r.n,
      })),
      topSearches: topSearches.map((r) => ({
        query: r.query,
        count: r.n,
        noResults: r.none,
      })),
      helplines: helplines.map((r) => ({ helpline: r.helpline, taps: r.n })),
      users: {
        byType: usersByType.map((r) => ({
          key: r.userType ?? 'unknown',
          count: r._count._all,
        })),
        byAge: usersByAge.map((r) => ({
          key: r.ageBand ?? 'unknown',
          count: r._count._all,
        })),
        byInstituteCategory: institutesByCategory.map((r) => ({
          key: r.category,
          count: r._count._all,
        })),
        topInstitutes: topInstitutes.map((r) => ({
          name: r.name,
          category: r.category,
          count: r._count._all,
        })),
        minInstituteGroup: MIN_INSTITUTE_GROUP,
      },
      devices: devicesByPlatform.map((r) => ({
        key: r.platform,
        count: r._count._all,
      })),
      content: contentCounts,
    };
  }
}
