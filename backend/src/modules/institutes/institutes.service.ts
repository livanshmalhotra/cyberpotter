import { HttpStatus, Injectable, Logger } from '@nestjs/common';
import { Clock } from '../../common/clock';
import type { InstituteCategory } from '../../common/enums';
import { ApiError } from '../../common/errors';
import { KvStore } from '../../common/kv.store';
import { PrismaService } from '../../common/prisma.service';
import { PlacesProvider, type PlaceSuggestion } from './places.provider';
import { normalizeText } from './text-match';

export const MIN_QUERY_LENGTH = 3;
const SUGGEST_CACHE_SEC = 24 * 60 * 60;
/** A picked suggestion must be saved within this time. */
const PICK_WINDOW_SEC = 60 * 60;
const REFRESH_AFTER_DAYS = 30;

const bad = (code: string, message: string) =>
  new ApiError(HttpStatus.BAD_REQUEST, code, message);

@Injectable()
export class InstitutesService {
  private readonly log = new Logger('Institutes');

  constructor(
    private readonly places: PlacesProvider,
    private readonly kv: KvStore,
    private readonly prisma: PrismaService,
    private readonly clock: Clock,
  ) {}

  get source() {
    return this.places.source;
  }

  /**
   * Suggestions for the dropdown. Fewer than 3 letters returns nothing, and
   * results are cached for a day per query, which keeps Places calls (and
   * cost) down. If Google fails the app can still save what the user typed.
   */
  async suggest(
    query: string,
    category: InstituteCategory,
    sessionToken?: string,
  ): Promise<PlaceSuggestion[]> {
    const q = normalizeText(query);
    if (q.length < MIN_QUERY_LENGTH) return [];

    const cacheKey = `inst:q:${this.places.source}:${category}:${q}`;
    let results = await this.kv.getJson<PlaceSuggestion[]>(cacheKey);
    if (!results) {
      try {
        results = await this.places.autocomplete(
          query.trim(),
          category,
          sessionToken,
        );
      } catch {
        throw new ApiError(
          HttpStatus.SERVICE_UNAVAILABLE,
          'SUGGESTIONS_UNAVAILABLE',
          "Suggestions aren't working right now. You can type your institute's name and save it.",
        );
      }
      await this.kv.setJson(cacheKey, results, SUGGEST_CACHE_SEC);
    }
    // Remember what we offered, so a pick can be saved by placeId alone.
    await Promise.all(
      results.map((r) =>
        this.kv.setJson(`inst:place:${r.placeId}`, r, PICK_WINDOW_SEC),
      ),
    );
    return results;
  }

  /** Turns a pick or a typed name into what we store on the user. */
  async resolve(input: {
    category: string;
    placeId?: string;
    name?: string;
    city?: string;
  }) {
    if (input.placeId) {
      const offered = await this.kv.getJson<PlaceSuggestion>(
        `inst:place:${input.placeId}`,
      );
      if (offered) {
        if (offered.category !== input.category)
          throw bad('VALIDATION', 'That institute is in a different category.');
        await this.prisma.instituteCache.upsert({
          where: { googlePlaceId: offered.placeId },
          create: {
            googlePlaceId: offered.placeId,
            name: offered.name,
            city: offered.city,
            category: offered.category,
            types: offered.types,
          },
          update: {
            name: offered.name,
            city: offered.city,
            types: offered.types,
            refreshedAt: this.clock.now(),
          },
        });
        return {
          name: offered.name,
          city: offered.city,
          placeId: offered.placeId,
          custom: false,
        };
      }
      const cached = await this.prisma.instituteCache.findUnique({
        where: { googlePlaceId: input.placeId },
      });
      const fresh =
        cached &&
        this.clock.now().getTime() - cached.refreshedAt.getTime() <
          REFRESH_AFTER_DAYS * 86_400_000;
      if (cached && fresh && cached.category === input.category) {
        return {
          name: cached.name,
          city: cached.city,
          placeId: cached.googlePlaceId,
          custom: false,
        };
      }
      throw bad(
        'SUGGESTION_EXPIRED',
        'Please search again and pick your institute from the list.',
      );
    }

    const name = input.name?.replace(/\s+/g, ' ').trim() ?? '';
    if ([...name].length < 2)
      throw bad('VALIDATION', "Enter your institute's name.");
    return {
      name,
      city: input.city?.trim() || null,
      placeId: null,
      custom: true,
    };
  }
}
