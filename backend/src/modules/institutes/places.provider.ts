import { Injectable, Logger } from '@nestjs/common';
import type { InstituteCategory } from '../../common/enums';
import { DEMO_INSTITUTES } from './demo-institutes';
import { fuzzyEquals, normalizeText } from './text-match';

export interface PlaceSuggestion {
  placeId: string;
  name: string;
  city: string | null;
  category: InstituteCategory;
  types: string[];
}

/** Institute autocomplete source. Google Places in deployed environments. */
export abstract class PlacesProvider {
  abstract readonly source: 'google' | 'demo';
  abstract autocomplete(
    query: string,
    category: InstituteCategory,
    sessionToken?: string,
  ): Promise<PlaceSuggestion[]>;
}

/**
 * Place types per category, for Places API (New) includedPrimaryTypes.
 * Coaching centres and workplaces have no reliable type, so they are not
 * filtered by type (still India only).
 */
const PRIMARY_TYPES: Record<InstituteCategory, string[]> = {
  school: ['school', 'primary_school', 'secondary_school', 'preschool'],
  college: ['university'],
  coaching: [],
  work: [],
};

interface AutocompleteResponse {
  suggestions?: {
    placePrediction?: {
      placeId: string;
      types?: string[];
      structuredFormat?: {
        mainText?: { text: string };
        secondaryText?: { text: string };
      };
      text?: { text: string };
    };
  }[];
}

/** Places API (New) Autocomplete. The key stays on the server. */
export class GooglePlacesProvider extends PlacesProvider {
  readonly source = 'google' as const;
  private readonly log = new Logger('Places');

  constructor(private readonly apiKey: string) {
    super();
  }

  async autocomplete(
    query: string,
    category: InstituteCategory,
    sessionToken?: string,
  ) {
    const types = PRIMARY_TYPES[category];
    const res = await fetch(
      'https://places.googleapis.com/v1/places:autocomplete',
      {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          'x-goog-api-key': this.apiKey,
        },
        body: JSON.stringify({
          input: query,
          includedRegionCodes: ['in'],
          languageCode: 'en',
          ...(types.length ? { includedPrimaryTypes: types } : {}),
          ...(sessionToken ? { sessionToken } : {}),
        }),
        signal: AbortSignal.timeout(4000),
      },
    );
    if (!res.ok) {
      this.log.error(`Places autocomplete failed: ${res.status}`);
      throw new Error('Places error');
    }
    const body = (await res.json()) as AutocompleteResponse;
    return (body.suggestions ?? [])
      .map((s) => s.placePrediction)
      .filter((p): p is NonNullable<typeof p> => !!p?.placeId)
      .slice(0, 5)
      .map((p) => ({
        placeId: p.placeId,
        name: p.structuredFormat?.mainText?.text ?? p.text?.text ?? '',
        city: cityFrom(p.structuredFormat?.secondaryText?.text),
        category,
        types: p.types ?? [],
      }));
  }
}

/** "Sector 12, R.K. Puram, New Delhi, Delhi, India" → "R.K. Puram, New Delhi". */
export function cityFrom(secondary?: string): string | null {
  if (!secondary) return null;
  const parts = secondary
    .split(',')
    .map((p) => p.trim())
    .filter(Boolean);
  if (parts.at(-1)?.toLowerCase() === 'india') parts.pop();
  if (parts.length >= 2) parts.pop(); // state
  return parts.slice(-2).join(', ') || null;
}

/**
 * Offline stand-in with the same 51-institute sample and scoring as the
 * app's DemoInstituteSearch. Used when GOOGLE_PLACES_API_KEY is not set.
 */
@Injectable()
export class DemoPlacesProvider extends PlacesProvider {
  readonly source = 'demo' as const;

  autocomplete(query: string, category: InstituteCategory) {
    return Promise.resolve(DemoPlacesProvider.search(query, category));
  }

  static search(
    query: string,
    category: InstituteCategory,
    limit = 5,
  ): PlaceSuggestion[] {
    const q = normalizeText(query);
    const terms = q.split(' ').filter(Boolean);
    if (q.length < 3 || !terms.length) return [];

    const scored: [number, PlaceSuggestion][] = [];
    DEMO_INSTITUTES.forEach(([cat, name, city, aliases], i) => {
      if (cat !== category) return;
      const words = normalizeText(`${name} ${city} ${aliases}`).split(' ');
      let score = 0;
      for (const t of terms) {
        let best = 0;
        for (const w of words) {
          if (w === t) {
            best = 3;
            break;
          } else if (w.startsWith(t)) best = Math.max(best, 2);
          else if (best < 1 && fuzzyEquals(t, w)) best = 1;
        }
        if (!best) return;
        score += best;
      }
      if (normalizeText(name).startsWith(q)) score += 2;
      scored.push([
        score,
        { placeId: `demo-place-${i}`, name, city, category: cat, types: [] },
      ]);
    });
    scored.sort((a, b) => b[0] - a[0] || a[1].name.localeCompare(b[1].name));
    return scored.slice(0, limit).map(([, s]) => s);
  }
}
