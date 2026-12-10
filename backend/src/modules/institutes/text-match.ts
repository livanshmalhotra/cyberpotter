// Port of the app's lib/services/text_match.dart, so server and offline
// search treat typos the same way ("jadavpr" finds Jadavpur).

export function normalizeText(s: string): string {
  return s
    .toLowerCase()
    .replace(/’/g, "'")
    .replace(/[^a-z0-9'\p{Script=Devanagari}\s]/gu, ' ')
    .replace(/'/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}

export function levenshtein(a: string, b: string): number {
  if (a === b) return 0;
  if (!a.length) return b.length;
  if (!b.length) return a.length;
  let prev = Array.from({ length: b.length + 1 }, (_, i) => i);
  let curr = new Array<number>(b.length + 1).fill(0);
  for (let i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      curr[j] = Math.min(curr[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost);
    }
    [prev, curr] = [curr, prev];
  }
  return prev[b.length];
}

/** One typo for words of 4+ letters, two for 7+. */
export function fuzzyEquals(a: string, b: string): boolean {
  if (a === b) return true;
  const shorter = Math.min(a.length, b.length);
  if (shorter < 4) return false;
  const allowed = shorter >= 7 ? 2 : 1;
  if (Math.abs(a.length - b.length) > allowed) return false;
  return levenshtein(a, b) <= allowed;
}
