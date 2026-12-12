// Arabic (MSA) text for owner-facing instructions, keyed by stable IDs.
// STATUS: checked by a native speaker on the team (12 Dec 2026), all texts in this file.
// Guideline snippets in docs/sources/guidelines.json (M5) have fr/en only; the
// Arabic lives here, keyed by snippet id, so M5's file is untouched. If M5 adds
// an "ar" field to a snippet, that value wins.
import type { Localized } from './types.js';

export const GUIDELINE_AR: Record<string, string> = {
  G01: 'افتح الباب بزاوية 90° وقِس الفتحة بين وجه الباب والحاجز المقابل.',
  G02: 'قِس أي عتبة أو درجة عند المدخل. حتى 13 مم قد تكفي حافة مائلة؛ وما فوق ذلك يتطلب منحدرًا.',
  G03: 'سجّل عدد الدرجات وارتفاعها حتى يمكن مشاركة البيانات لاحقًا.',
  G04: 'قِس الارتفاع الكلي للمنحدر وطوله الأفقي؛ يحسب الخادم الميل.',
  G05: 'تحقق من العرض الصافي، ومن مساحات الاستواء في الأعلى والأسفل، ومن الدرابزين عندما يتجاوز الارتفاع 150 مم.',
  G06: 'قِس أضيق نقطة على المسار من المدخل إلى الطاولات والمرحاض.',
  G07: 'تحقق من ثلاثة عناصر بشكل منفصل: عرض الباب، مساحة الدوران في الداخل، مقابض الاستناد على الجدار الجانبي والخلفي. اللافتة وحدها لا تكفي.',
  G08: 'قِس الموقف المخصص وممر الوصول إليه، أو اكتب «لا يوجد موقف» مع ذكر السبب.',
  G09: 'قِس الارتفاع الحر تحت إحدى الطاولات والمساحة الأرضية بجانبها.',
  G10: 'عُدّ الدرجات في كل مسار وبيّن إن كان هناك مدخل آخر يتجنبها.',
  G11: 'تنطبق المعايير التقنية الجزائرية. استشر خبيرًا مؤهلًا قبل أي تصريح بالمطابقة.',
  G12: 'أضف فترات هادئة مؤرخة (مثلًا صباح أيام الأسبوع).',
};

/** Add the Arabic text to a guideline action unless the snippet already has one. */
export function withArabic(snippetId: string, action: Localized): Localized {
  return action.ar || !GUIDELINE_AR[snippetId] ? action : { ...action, ar: GUIDELINE_AR[snippetId] };
}

/** Follow-up request texts used by the fixed evidence rules (inspectContribution). */
export const RULE_TEXT: Record<string, Localized> = {
  door: {
    en: 'Open the door fully and measure the clear opening in cm with a tape measure.',
    fr: "Ouvrez la porte en grand et mesurez l'ouverture libre en cm avec un mètre ruban.",
    ar: 'افتح الباب بالكامل وقِس عرض الفتحة الصافية بالسنتيمتر باستعمال شريط قياس.',
  },
  approach: {
    en: 'Upload one wide photo showing the full route from the street to inside the entrance, and a close-up of the door threshold.',
    fr: "Ajoutez une photo large montrant tout le trajet, de la rue jusqu'à l'intérieur de l'entrée, et une photo rapprochée du seuil de la porte.",
    ar: 'أضف صورة واسعة تُظهر المسار كاملًا من الشارع إلى داخل المدخل، وصورة قريبة لعتبة الباب.',
  },
  ramp: {
    en: 'Measure the ramp rise and length in cm.',
    fr: 'Mesurez la hauteur et la longueur de la rampe en cm.',
    ar: 'قِس ارتفاع المنحدر وطوله بالسنتيمتر.',
  },
  stairs: {
    en: 'Count the steps and say if another entrance avoids them.',
    fr: "Comptez les marches et indiquez si une autre entrée permet de les éviter.",
    ar: 'عُدّ الدرجات وبيّن إن كان هناك مدخل آخر يتجنبها.',
  },
  wc: {
    en: 'Measure the WC door width and the free turning space inside, and photograph the grab bars.',
    fr: "Mesurez la largeur de la porte des WC et l'espace libre de rotation, et photographiez les barres d'appui.",
    ar: 'قِس عرض باب المرحاض ومساحة الدوران الحرة في الداخل، وصوّر مقابض الاستناد.',
  },
  interior: {
    en: 'Measure the narrowest point between the entrance, tables and WC in cm.',
    fr: "Mesurez en cm le passage le plus étroit entre l'entrée, les tables et les WC.",
    ar: 'قِس بالسنتيمتر أضيق نقطة بين المدخل والطاولات والمرحاض.',
  },
  seating: {
    en: 'Measure the free height under one table in cm.',
    fr: 'Mesurez en cm la hauteur libre sous une table.',
    ar: 'قِس بالسنتيمتر الارتفاع الحر تحت إحدى الطاولات.',
  },
  parking: {
    en: 'Photograph the reserved bay and the path to the entrance.',
    fr: "Photographiez la place réservée et le chemin jusqu'à l'entrée.",
    ar: 'صوّر الموقف المخصص والطريق إلى المدخل.',
  },
};

/** Why each checklist item matters (improvementPlan). */
export const RATIONALE: Record<'barrier' | 'reported' | 'conflict' | 'stale' | 'unknown' | 'preference', Localized> = {
  barrier: {
    en: 'A moderator verified this barrier. People who need this feature are told the venue is incompatible.',
    fr: 'Un modérateur a vérifié cet obstacle. Les personnes qui ont besoin de ce critère voient le lieu comme incompatible.',
    ar: 'تحقق مشرف من هذا العائق. من يحتاج هذا المعيار يرى أن المكان غير ملائم.',
  },
  reported: {
    en: 'A problem was reported but not verified. Current evidence cannot establish compatibility.',
    fr: "Un problème a été signalé mais pas vérifié. Les preuves actuelles ne permettent pas d'établir la compatibilité.",
    ar: 'تم الإبلاغ عن مشكلة دون التحقق منها. الأدلة الحالية لا تكفي لإثبات الملاءمة.',
  },
  conflict: {
    en: 'Reports disagree, so this feature cannot count as a match until it is rechecked.',
    fr: "Les signalements se contredisent : ce critère ne peut pas compter tant qu'il n'est pas revérifié.",
    ar: 'التقارير متعارضة، لذا لا يُحتسب هذا المعيار حتى تتم إعادة التحقق منه.',
  },
  stale: {
    en: 'The last verification has expired. People see "needs recheck" until new evidence is verified.',
    fr: 'La dernière vérification a expiré. Les personnes voient « à revérifier » tant que de nouvelles preuves ne sont pas vérifiées.',
    ar: 'انتهت صلاحية آخر تحقق. يرى الناس «يحتاج إعادة تحقق» حتى يتم التحقق من أدلة جديدة.',
  },
  unknown: {
    en: 'No verified evidence yet. Anyone who needs this feature sees "needs confirmation".',
    fr: "Aucune preuve vérifiée. Toute personne qui a besoin de ce critère voit « à confirmer ».",
    ar: 'لا توجد أدلة متحقق منها بعد. من يحتاج هذا المعيار يرى «يحتاج تأكيدًا».',
  },
  preference: {
    en: 'Optional information that helps people choose; it never blocks a match.',
    fr: "Information facultative qui aide à choisir ; elle ne bloque jamais une correspondance.",
    ar: 'معلومة اختيارية تساعد على الاختيار، ولا تمنع أي تطابق أبدًا.',
  },
};

// ---------------------------------------------------------------- checklist display texts

export type IssueKind =
  | 'verified_barrier' | 'conflicts_verified' | 'conflicting' | 'expired' | 'reported_problem'
  | 'reported_check' | 'reported_unverified' | 'no_evidence' | 'no_dated_info' | 'dated_info_expired';

const ISSUE: Record<IssueKind, { fr: string; ar: string; en: string }> = {
  verified_barrier: { fr: 'Obstacle vérifié : {f}', ar: 'عائق متحقق منه: {f}', en: 'Verified barrier: {f}' },
  conflicts_verified: { fr: 'Nouveau signalement contraire à la vérification : {f}', ar: 'بلاغ جديد يخالف ما تم التحقق منه: {f}', en: 'New report contradicts the verified state: {f}' },
  conflicting: { fr: 'Signalements contradictoires : {f}', ar: 'بلاغات متعارضة: {f}', en: 'Conflicting reports: {f}' },
  expired: { fr: 'Vérification expirée : {f}', ar: 'انتهت صلاحية التحقق: {f}', en: 'Verification expired: {f}' },
  reported_problem: { fr: 'Problème signalé, non vérifié : {f}', ar: 'مشكلة مُبلَّغ عنها دون تحقق: {f}', en: 'Problem reported, not verified: {f}' },
  reported_check: { fr: 'Signalé, à vérifier : {f}', ar: 'مُبلَّغ عنه، يحتاج تحققًا: {f}', en: 'Reported, needs verification: {f}' },
  reported_unverified: { fr: 'Signalé, non vérifié : {f}', ar: 'مُبلَّغ عنه دون تحقق: {f}', en: 'Reported, not verified: {f}' },
  no_evidence: { fr: 'Aucune preuve vérifiée : {f}', ar: 'لا يوجد دليل متحقق منه: {f}', en: 'No verified evidence: {f}' },
  no_dated_info: { fr: 'Aucune information datée : {f}', ar: 'لا توجد معلومة مؤرخة: {f}', en: 'No dated information: {f}' },
  dated_info_expired: { fr: 'Information datée expirée : {f}', ar: 'انتهت صلاحية المعلومة المؤرخة: {f}', en: 'Dated information expired: {f}' },
};

/** Ready-to-show issue line. The review quote, if any, is kept in its original language. */
export function issueText(kind: IssueKind, label: Localized, quote?: string | null): Localized {
  const out: Localized = {};
  for (const l of ['fr', 'ar', 'en'] as const) {
    const name = label[l] || label.fr || label.en || '';
    out[l] = ISSUE[kind][l].replace('{f}', name) + (quote ? ` « ${quote} »` : '');
  }
  return out;
}

const UNIT: Record<string, { fr: string; ar: string; en: string }> = {
  cm: { fr: 'cm', ar: 'سنتيمتر', en: 'cm' },
  steps: { fr: 'marches', ar: 'درجات', en: 'steps' },
};

const EVIDENCE: Record<string, { fr: string; ar: string; en: string }> = {
  measurement: { fr: 'Mesure au mètre ruban en {u}', ar: 'قياس بشريط القياس بال{u}', en: 'Tape measurement in {u}' },
  measurement_and_photos: { fr: 'Mesures en {u} et photos', ar: 'قياسات بال{u} وصور', en: 'Measurements in {u} and photos' },
  count: { fr: 'Nombre de {u}', ar: 'عدد ال{u}', en: 'Count of {u}' },
  count_and_measurement: { fr: 'Nombre et hauteur des marches en {u}', ar: 'عدد الدرجات وارتفاعها بال{u}', en: 'Step count and height in {u}' },
  composite: { fr: 'Trois vérifications séparées, mesures en {u}', ar: 'ثلاث عمليات تحقق منفصلة، القياسات بال{u}', en: 'Three separate checks, measurements in {u}' },
  photo: { fr: 'Photo', ar: 'صورة', en: 'Photo' },
  note: { fr: 'Note écrite', ar: 'ملاحظة مكتوبة', en: 'Written note' },
};

/** Ready-to-show evidence line from a guideline evidence_request ({kind, unit, photo, date_required}). */
export function evidenceText(req: Record<string, unknown> | null | undefined): Localized | null {
  if (!req || typeof req.kind !== 'string') return null;
  const tpl = EVIDENCE[req.kind] ?? EVIDENCE.measurement;
  const u = UNIT[String(req.unit ?? 'cm')] ?? UNIT.cm;
  const out: Localized = {};
  for (const l of ['fr', 'ar', 'en'] as const) {
    const parts = [tpl[l].replace('{u}', u[l])];
    if (req.photo && req.kind !== 'photo') parts.push({ fr: 'avec photo', ar: 'مع صورة', en: 'with a photo' }[l]);
    if (req.date_required) parts.push({ fr: 'datée', ar: 'مؤرخ', en: 'dated' }[l]);
    out[l] = l === 'ar' ? parts.join('، ') : parts.join(', ');
  }
  return out;
}
