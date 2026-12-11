// Small multilingual keyword lexicon (Darija Latin/Arabic script, French,
// Arabic, English). Used ONLY by the offline mock provider and the manual
// fallback parser, never to overrule live model output. Keep entries
// normalized (see registry.normalize): lower-case, no accents.

export const STEP_FREE_PHRASES = [
  'no steps', 'no step', 'step-free', 'step free', 'without steps', 'no stairs',
  'sans marche', 'sans marches', 'sans escalier', 'plain-pied', 'plain pied', 'de plain pied',
  'bla drouj', 'bla daraj', 'bla escalier', 'bla marches', 'bla madrouj',
  'بدون درج', 'بلا درج', 'بدون درجات',
];

export const QUIET_WORDS = [
  'quiet', 'calm', 'calme', 'tranquille', 'silencieux', 'peu bruyant',
  'hadi', 'hadya', 'hadia', 'mhani', 'bla hess', 'bla 3jaj',
  'هادئ', 'هادئة', 'هادي', 'هادية', 'هدوء',
];

/** Strong words that make a query term essential instead of preferred. */
export const MUST_WORDS = ['must', 'need', 'obligatoire', 'il faut', 'indispensable', 'lazem', 'lazm', 'لازم', 'ضروري'];

export const FEATURE_WORDS: Record<string, string[]> = {
  door_clearance: ['door', 'doorway', 'porte', 'entree large', 'lbab', 'bab', 'الباب', 'باب'],
  accessible_wc: ['toilet', 'toilets', 'wc', 'restroom', 'toilettes', 'twalet', 'toilette', 'bit lma', 'مرحاض', 'حمام', 'دورة المياه'],
  accessible_parking: ['parking', 'stationnement', 'blasa', 'park', 'موقف', 'باركينغ'],
  accessible_seating: ['table', 'tables', 'seating', 'chaise', 'chaises', 'tabla', 'tawla', 'طاولة', 'كراسي'],
  interior_circulation: ['aisle', 'aisles', 'allee', 'allees', 'passage', 'espace interieur', 'circulation', 'mamar', 'ممر'],
  ramp: ['ramp', 'rampe', 'pente', 'mounta', 'منحدر'],
  stairs: ['stairs', 'steps', 'step', 'escalier', 'escaliers', 'marche', 'marches', 'drouj', 'daraj', 'madrouj', 'درج', 'درجات', 'سلالم'],
};

/** Review cues that a door/aisle is narrow or a route is blocked. */
export const NARROW_WORDS = ['dayeq', 'dayqa', 'dayka', 'diq', 'etroit', 'etroite', 'etroits', 'etroites', 'narrow', 'ضيق', 'ضيقة'];
export const BLOCKED_WORDS = ['blocked', 'bloque', 'bloquee', 'msdoud', 'masdoud', 'mabloqui', 'encombre', 'مسدود', 'مغلق'];
export const POSITIVE_WORDS = ['kayen', 'kayna', 'il y a', 'there is', 'available', 'disponible', 'يوجد', 'كاين', 'كاينة'];
export const NEGATIVE_WORDS = ['makach', 'makanch', 'pas de', 'no ', 'none', 'aucun', 'لا يوجد', 'ماكاش'];

/** Mentions people make that are outside the 8-check registry. */
export const UNSUPPORTED_HINTS: Record<string, string> = {
  braille: 'braille',
  'sign language': 'sign_language_support',
  'langue des signes': 'sign_language_support',
  elevator: 'elevator',
  ascenseur: 'elevator',
  asansour: 'elevator',
  wifi: 'wifi',
  menu: 'menu',
  music: 'music',
  musique: 'music',
};

export function containsAny(haystack: string, words: string[]): string | null {
  for (const w of words) {
    if (!w) continue;
    // whole-word match for Latin words; substring for Arabic script
    const isLatin = /^[\x00-\x7F]+$/.test(w);
    if (isLatin) {
      const re = new RegExp(`(^|[^a-z0-9])${w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}($|[^a-z0-9])`);
      if (re.test(haystack)) return w;
    } else if (haystack.includes(w)) {
      return w;
    }
  }
  return null;
}
