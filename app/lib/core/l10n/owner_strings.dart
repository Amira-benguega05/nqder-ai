import '../models/models.dart';
import 'strings.dart';

/// Establishment and moderation copy. Fixed texts (consent, AI label,
/// non-certification, recognition) follow docs/product_decisions/trust.md.
extension OwnerStrings on S {
  String get signInOwnerTitle => tr('signInOwnerTitle');
  String get signInModTitle => tr('signInModTitle');
  String get signInOwnerIntro => tr('signInOwnerIntro');
  String get signInModIntro => tr('signInModIntro');
  String get emailLabel => tr('emailLabel');
  String get passwordLabel => tr('passwordLabel');
  String get showPassword => tr('showPassword');
  String get hidePassword => tr('hidePassword');
  String get signIn => tr('signIn');
  String get signingIn => tr('signingIn');
  String get signOut => tr('signOut');
  String get emailInvalid => tr('emailInvalid');
  String get passwordRequired => tr('passwordRequired');
  String authError(String code, {String role = ''}) =>
      tr('authErr_$code').replaceAll('{r}', role);
  String get demoModeTitle => tr('demoModeTitle');
  String get demoModeBody => tr('demoModeBody');
  String get continueDemo => tr('continueDemo');
  String signedInAs(String who) => tr('signedInAs').replaceAll('{e}', who);
  String get roleOwner => tr('roleOwner');
  String get roleModerator => tr('roleModerator');
  String get modeCitizen => tr('modeCitizen');
  String get modeOwner => tr('modeOwner');
  String get modeModerator => tr('modeModerator');

  String get ownerTitle => tr('ownerTitle');
  String ownerSignedIn(String venue) =>
      tr('ownerSignedIn').replaceAll('{v}', venue);
  String coverage(int n, int m) =>
      tr('coverage').replaceAll('{n}', '$n').replaceAll('{m}', '$m');
  String get startInspection => tr('startInspection');
  String get inspectionIntro => tr('inspectionIntro');
  String get checklistTitle => tr('checklistTitle');
  String get checklistIntro => tr('checklistIntro');
  String get seeChecklist => tr('seeChecklist');
  String get recognitionTitle => tr('recognitionTitle');
  String get profileTitle => tr('profileTitle');
  String get shareProfile => tr('shareProfile');
  String get profileCopied => tr('profileCopied');
  String get verifiedCriteria => tr('verifiedCriteria');
  String get profileFree => tr('profileFree');
  String get seeProfile => tr('seeProfile');
  String get recognitionNone => tr('recognitionNone');
  String get recognitionNoneTitle => tr('recognitionNoneTitle');
  String recognitionText(String date, String criteria, String until) =>
      tr('recognitionText')
          .replaceAll('{d}', date)
          .replaceAll('{c}', criteria)
          .replaceAll('{e}', until);
  String get noOwnedVenue => tr('noOwnedVenue');

  String get inspectTitle => tr('inspectTitle');
  String get inspectSection => tr('inspectSection');
  String get inspectReview => tr('inspectReview');
  String get inspectReviewHint => tr('inspectReviewHint');
  String get analyze => tr('analyze');
  String get analyzing => tr('analyzing');
  String get needInput => tr('needInput');
  String get inspectConsentRequired => tr('inspectConsentRequired');

  String get findingsTitle => tr('findingsTitle');
  String get aiLabel => tr('aiLabel');
  String get recordedBadge => tr('recordedBadge');
  String obsSource(String source) => tr('obsSource_$source');

  /// Known labels are translated; anything else the live AI returns falls
  /// back to a sentence built from its source and polarity.
  String observationLabel(Observation o) => has('obs_${o.observation}')
      ? tr('obs_${o.observation}')
      : tr('obsPol_${o.source == 'photo' ? 'photo' : 'review'}_${o.polarity}');
  String obsLabel(String observation) => tr('obs_$observation');
  String aiModeBadge(String mode, String? date) =>
      tr('aiMode_$mode').replaceAll('{d}', date ?? '');
  String get seenOnPhoto => tr('seenOnPhoto');
  String get unsupportedTopics => tr('unsupportedTopics');
  String get notEstablished => tr('notEstablished');
  String get keepFinding => tr('keepFinding');
  String get discardFinding => tr('discardFinding');
  String get discarded => tr('discarded');
  String get requestsTitle => tr('requestsTitle');
  String get provide => tr('provide');
  String get provided => tr('provided');
  String get submitFindings => tr('submitFindings');
  String get findingsSent => tr('findingsSent');
  String get noFindings => tr('noFindings');
  String get kindPhoto => tr('kindPhoto');
  String get kindMeasurement => tr('kindMeasurement');

  String get followTitle => tr('followTitle');
  String get valueLabel => tr('valueLabel');
  String get measuredOnLabel => tr('measuredOnLabel');
  String get notesLabel => tr('notesLabel');
  String get ownerCannotVerify => tr('ownerCannotVerify');
  String get submitMeasure => tr('submitMeasure');
  String get measureSent => tr('measureSent');
  String get valueInvalid => tr('valueInvalid');
  String get addEvidencePhoto => tr('addEvidencePhoto');

  String priority(ChecklistPriority p) => tr('prio_${p.name}');
  String status(ChecklistStatus st) => tr('status_${st.name}');
  String get actionLabel => tr('actionLabel');
  String get evidenceNeeded => tr('evidenceNeeded');
  String get referenceLabel => tr('referenceLabel');
  String get referenceNote => tr('referenceNote');
  String get provideEvidence => tr('provideEvidence');
  String get doneSection => tr('doneSection');

  String get modTitle => tr('modTitle');
  String get modIntro => tr('modIntro');
  String get modEmpty => tr('modEmpty');
  String get modEmptyBody => tr('modEmptyBody');
  String get modSignedIn => tr('modSignedIn');
  String submittedByOwnerOn(String d) =>
      tr('submittedByOwnerOn').replaceAll('{d}', d);
  String submittedByOn(String who, String d) =>
      tr('submittedByOn').replaceAll('{w}', who).replaceAll('{d}', d);
  String get approve => tr('approve');
  String get reject => tr('reject');
  String get decisionReason => tr('decisionReason');
  String get reasonHint => tr('reasonHint');
  String get reasonRequired => tr('reasonRequired');
  String get approvedMsg => tr('approvedMsg');
  String get rejectedMsg => tr('rejectedMsg');
  String get correctedValue => tr('correctedValue');
  String evidenceKind(String kind) => tr('kind_$kind');
  String get photoAttached => tr('photoAttached');
  String get selfReviewError => tr('selfReviewError');
  String get presenceLabel => tr('presenceLabel');
  String get reviewKind => tr('reviewKind');
  String get publishReview => tr('publishReview');
  String get reviewPublished => tr('reviewPublished');
  String get reviewRejected => tr('reviewRejected');
  String get reviewReasonHint => tr('reviewReasonHint');
  String get recognitionsTitle => tr('recognitionsTitle');
  String get recognitionsIntro => tr('recognitionsIntro');
  String get recognitionNoneShort => tr('recognitionNoneShort');
  String activeUntil(String d) => tr('activeUntil').replaceAll('{d}', d);
  String get scopeLabel => tr('scopeLabel');
  String get eligibleNone => tr('eligibleNone');
  String get issueRecognition => tr('issueRecognition');
  String get revokeRecognition => tr('revokeRecognition');
  String get recognitionIssued => tr('recognitionIssued');
  String get recognitionRevoked => tr('recognitionRevoked');
  String verifiedFor(String c) => tr('verifiedFor').replaceAll('{c}', c);
  String get valuePresent => tr('valuePresent');
  String get valueAbsent => tr('valueAbsent');
  String get presenceRequired => tr('presenceRequired');
  String get valueRequired => tr('valueRequired');
}

const ownerStrings = <String, Map<String, String>>{
  'signInOwnerTitle': {
    'fr': 'Espace établissement',
    'ar': 'فضاء المؤسسة',
    'en': 'Venue space'
  },
  'signInModTitle': {
    'fr': 'Espace modération',
    'ar': 'فضاء المراجعة',
    'en': 'Moderation space'
  },
  'signInOwnerIntro': {
    'fr':
        'Connectez-vous avec le compte de votre établissement. Les citoyens n’ont pas besoin de compte.',
    'ar': 'سجّل الدخول بحساب مؤسستك. المواطنون لا يحتاجون إلى حساب.',
    'en': 'Sign in with your venue’s account. Citizens don’t need an account.',
  },
  'signInModIntro': {
    'fr':
        'Réservé aux modérateurs indépendants. Chaque décision est enregistrée.',
    'ar': 'مخصص للمشرفين المستقلين. كل قرار يُسجَّل.',
    'en': 'For independent moderators only. Every decision is recorded.',
  },
  'emailLabel': {
    'fr': 'Adresse email',
    'ar': 'البريد الإلكتروني',
    'en': 'Email address'
  },
  'passwordLabel': {
    'fr': 'Mot de passe',
    'ar': 'كلمة المرور',
    'en': 'Password'
  },
  'showPassword': {
    'fr': 'Afficher le mot de passe',
    'ar': 'إظهار كلمة المرور',
    'en': 'Show password'
  },
  'hidePassword': {
    'fr': 'Masquer le mot de passe',
    'ar': 'إخفاء كلمة المرور',
    'en': 'Hide password'
  },
  'signIn': {'fr': 'Se connecter', 'ar': 'تسجيل الدخول', 'en': 'Sign in'},
  'signingIn': {
    'fr': 'Connexion…',
    'ar': 'جارٍ تسجيل الدخول…',
    'en': 'Signing in…'
  },
  'signOut': {'fr': 'Se déconnecter', 'ar': 'تسجيل الخروج', 'en': 'Sign out'},
  'emailInvalid': {
    'fr': 'Entrez une adresse email valide.',
    'ar': 'أدخل بريداً إلكترونياً صحيحاً.',
    'en': 'Enter a valid email address.'
  },
  'passwordRequired': {
    'fr': 'Entrez votre mot de passe.',
    'ar': 'أدخل كلمة المرور.',
    'en': 'Enter your password.'
  },
  'authErr_wrong-credentials': {
    'fr': 'Email ou mot de passe incorrect.',
    'ar': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
    'en': 'Wrong email or password.',
  },
  'authErr_no-role': {
    'fr': 'Ce compte n’a pas le rôle {r}. Demandez à l’équipe de l’ajouter.',
    'ar': 'هذا الحساب لا يملك دور {r}. اطلب من الفريق إضافته.',
    'en': 'This account doesn’t have the {r} role. Ask the team to add it.',
  },
  'authErr_too-many-requests': {
    'fr': 'Trop d’essais. Réessayez dans quelques minutes.',
    'ar': 'محاولات كثيرة. أعد المحاولة بعد بضع دقائق.',
    'en': 'Too many attempts. Try again in a few minutes.',
  },
  'authErr_network': {
    'fr': 'Pas de connexion internet. Vérifiez-la et réessayez.',
    'ar': 'لا يوجد اتصال بالإنترنت. تحقق منه وأعد المحاولة.',
    'en': 'No internet connection. Check it and try again.',
  },
  'authErr_unknown': {
    'fr': 'Connexion impossible. Réessayez.',
    'ar': 'تعذر تسجيل الدخول. أعد المحاولة.',
    'en': 'Couldn’t sign in. Try again.'
  },
  'authErr_demo-mode': {
    'fr': 'Aucun serveur connecté : utilisez le compte de démonstration.',
    'ar': 'لا يوجد خادم متصل: استعمل الحساب التجريبي.',
    'en': 'No server connected: use the demo account.',
  },
  'demoModeTitle': {
    'fr': 'Mode démo',
    'ar': 'الوضع التجريبي',
    'en': 'Demo mode'
  },
  'demoModeBody': {
    'fr':
        'Aucun serveur n’est connecté : l’application utilise des données de démonstration.',
    'ar': 'لا يوجد خادم متصل: يستعمل التطبيق بيانات تجريبية.',
    'en': 'No server is connected: the app uses demo data.',
  },
  'continueDemo': {
    'fr': 'Continuer avec le compte de démonstration',
    'ar': 'المتابعة بالحساب التجريبي',
    'en': 'Continue with the demo account',
  },
  'signedInAs': {
    'fr': 'Connecté : {e}',
    'ar': 'متصل: {e}',
    'en': 'Signed in: {e}'
  },
  'roleOwner': {
    'fr': 'propriétaire',
    'ar': 'صاحب المؤسسة',
    'en': 'venue owner'
  },
  'roleModerator': {'fr': 'modérateur', 'ar': 'مشرف', 'en': 'moderator'},
  'modeCitizen': {'fr': 'Citoyen', 'ar': 'مواطن', 'en': 'Citizen'},
  'modeOwner': {'fr': 'Établissement', 'ar': 'المؤسسة', 'en': 'Venue'},
  'modeModerator': {'fr': 'Modération', 'ar': 'المراجعة', 'en': 'Moderation'},
  'ownerTitle': {'fr': 'Mon établissement', 'ar': 'مؤسستي', 'en': 'My venue'},
  'ownerSignedIn': {
    'fr': 'Compte de démonstration : propriétaire de {v}',
    'ar': 'حساب تجريبي: صاحب {v}',
    'en': 'Demo account: owner of {v}',
  },
  'coverage': {
    'fr': '{n} contrôles vérifiés sur {m}',
    'ar': 'تم التحقق من {n} من أصل {m}',
    'en': '{n} of {m} checks verified',
  },
  'startInspection': {
    'fr': 'Nouvelle inspection',
    'ar': 'فحص جديد',
    'en': 'New inspection'
  },
  'inspectionIntro': {
    'fr':
        'Montrez une partie du lieu. L’IA repère ce qui est visible et vous dit quelle preuve manque.',
    'ar':
        'أظهر جزءاً من المكان. يرصد الذكاء الاصطناعي ما هو ظاهر ويخبرك بالدليل الناقص.',
    'en':
        'Show part of your venue. The AI spots what is visible and tells you which evidence is missing.',
  },
  'checklistTitle': {
    'fr': 'Plan d’amélioration',
    'ar': 'خطة التحسين',
    'en': 'Improvement plan'
  },
  'checklistIntro': {
    'fr':
        'Les actions les plus importantes d’abord, établies à partir de vos preuves actuelles.',
    'ar': 'الإجراءات الأهم أولاً، بناءً على أدلتك الحالية.',
    'en': 'Most important actions first, based on your current evidence.',
  },
  'seeChecklist': {
    'fr': 'Voir tout le plan',
    'ar': 'عرض الخطة كاملة',
    'en': 'See the full plan'
  },
  'profileTitle': {
    'fr': 'Profil public',
    'ar': 'الملف العام',
    'en': 'Public profile'
  },
  'shareProfile': {
    'fr': 'Copier pour partager',
    'ar': 'انسخ للمشاركة',
    'en': 'Copy to share'
  },
  'seeProfile': {
    'fr': 'Voir le profil public',
    'ar': 'عرض الملف العام',
    'en': 'See the public profile'
  },
  'profileCopied': {
    'fr': 'Texte copié. Collez-le sur vos réseaux ou votre vitrine.',
    'ar': 'تم نسخ النص. الصقه في حساباتك أو واجهة محلك.',
    'en': 'Text copied. Paste it on your social pages or shop window.',
  },
  'verifiedCriteria': {
    'fr': 'Critères vérifiés',
    'ar': 'المعايير المحققة',
    'en': 'Verified criteria'
  },
  'profileFree': {
    'fr':
        'Ce profil est gratuit. Seuls les critères vérifiés par un modérateur indépendant y figurent, jusqu’à leur date d’expiration.',
    'ar':
        'هذا الملف مجاني. لا تظهر فيه إلا المعايير التي تحقق منها مشرف مستقل، حتى تاريخ انتهائها.',
    'en':
        'This profile is free. It only lists criteria checked by an independent moderator, until they expire.',
  },
  'recognitionTitle': {
    'fr': 'Reconnaissance',
    'ar': 'الاعتراف',
    'en': 'Recognition'
  },
  'recognitionNoneTitle': {
    'fr': 'Pas encore de reconnaissance',
    'ar': 'لا يوجد اعتراف بعد',
    'en': 'No recognition yet',
  },
  'recognitionNone': {
    'fr':
        'Elle apparaît quand un modérateur indépendant a vérifié vos preuves. Elle ne s’achète pas.',
    'ar': 'يظهر عندما يتحقق مشرف مستقل من أدلتك، ولا يمكن شراؤه.',
    'en':
        'It appears once an independent moderator has checked your evidence. It cannot be bought.',
  },
  'recognitionText': {
    'fr':
        'Vérifié par un modérateur indépendant le {d} pour : {c}. Valable jusqu’au {e}.',
    'ar': 'تحقق منه مراجع مستقل في {d} للمعايير التالية: {c}. صالح حتى {e}.',
    'en':
        'Checked by an independent moderator on {d} for: {c}. Valid until {e}.',
  },
  'noOwnedVenue': {
    'fr': 'Aucun établissement n’est lié à ce compte.',
    'ar': 'لا توجد مؤسسة مرتبطة بهذا الحساب.',
    'en': 'No venue is linked to this account.',
  },
  'inspectTitle': {
    'fr': 'Inspection guidée',
    'ar': 'فحص موجّه',
    'en': 'Guided inspection'
  },
  'inspectSection': {
    'fr': 'Partie inspectée',
    'ar': 'الجزء المفحوص',
    'en': 'Part inspected'
  },
  'inspectReview': {
    'fr': 'Ce que vous voulez signaler',
    'ar': 'ما تريد الإبلاغ عنه',
    'en': 'What you want to report'
  },
  'inspectReviewHint': {
    'fr':
        'En darja, en français ou en arabe. Ex. : Kayen ramp f lmedkhal, bessah lbab dayeq.',
    'ar':
        'بالدارجة أو الفرنسية أو العربية. مثال: Kayen ramp f lmedkhal, bessah lbab dayeq.',
    'en':
        'In Darja, French, Arabic or English. E.g. Kayen ramp f lmedkhal, bessah lbab dayeq.',
  },
  'analyze': {
    'fr': 'Analyser avec l’IA',
    'ar': 'حلل بالذكاء الاصطناعي',
    'en': 'Analyse with AI'
  },
  'analyzing': {
    'fr': 'L’IA analyse la photo et le texte',
    'ar': 'يحلل الذكاء الاصطناعي الصورة والنص',
    'en': 'The AI is analysing the photo and text',
  },
  'needInput': {
    'fr': 'Ajoutez une photo ou un texte.',
    'ar': 'أضف صورة أو نصاً.',
    'en': 'Add a photo or some text.'
  },
  'inspectConsentRequired': {
    'fr': 'Cochez l’autorisation pour lancer l’analyse.',
    'ar': 'ضع علامة على الموافقة لبدء التحليل.',
    'en': 'Tick the consent box to start the analysis.',
  },
  'findingsTitle': {
    'fr': 'Ce que l’IA a relevé',
    'ar': 'ما رصده الذكاء الاصطناعي',
    'en': 'What the AI found'
  },
  'aiLabel': {
    'fr': 'Suggestion de l’IA : non vérifiée. Un modérateur doit la confirmer.',
    'ar': 'اقتراح من الذكاء الاصطناعي: غير مُتحقَّق منه. يجب أن يؤكده مشرف.',
    'en': 'AI suggestion: not verified. A moderator must confirm it.',
  },
  'recordedBadge': {
    'fr': 'Réponse de démonstration enregistrée, IA non connectée',
    'ar': 'رد تجريبي مسجل، الذكاء الاصطناعي غير متصل',
    'en': 'Recorded demo response, AI not connected',
  },
  'obsSource_photo': {
    'fr': 'Vu sur la photo',
    'ar': 'ظاهر في الصورة',
    'en': 'Seen in the photo'
  },
  'obsSource_review': {
    'fr': 'Dans votre texte',
    'ar': 'في نصك',
    'en': 'In your text'
  },
  'obs_steps_visible': {
    'fr': 'Marches visibles',
    'ar': 'درجات ظاهرة',
    'en': 'Visible steps'
  },
  'obs_ramp_visible': {
    'fr': 'Rampe visible',
    'ar': 'منحدر ظاهر',
    'en': 'Visible ramp'
  },
  'obs_reported_ramp': {
    'fr': 'Rampe signalée',
    'ar': 'منحدر مُبلغ عنه',
    'en': 'Ramp reported'
  },
  'obs_reported_quiet_time': {
    'fr': 'Moment calme signalé',
    'ar': 'وقت هادئ مُبلغ عنه',
    'en': 'Quiet time reported'
  },
  'obsPol_photo_positive': {
    'fr': 'Visible sur la photo',
    'ar': 'ظاهر في الصورة',
    'en': 'Visible on the photo'
  },
  'obsPol_photo_negative': {
    'fr': 'Obstacle visible sur la photo',
    'ar': 'عائق ظاهر في الصورة',
    'en': 'Barrier visible on the photo'
  },
  'obsPol_photo_uncertain': {
    'fr': 'Pas clair sur la photo',
    'ar': 'غير واضح في الصورة',
    'en': 'Not clear on the photo'
  },
  'obsPol_review_positive': {
    'fr': 'Signalé présent',
    'ar': 'أُبلغ عن وجوده',
    'en': 'Reported present'
  },
  'obsPol_review_negative': {
    'fr': 'Signalé comme obstacle',
    'ar': 'أُبلغ عنه كعائق',
    'en': 'Reported as a barrier'
  },
  'obsPol_review_uncertain': {
    'fr': 'Signalé, à préciser',
    'ar': 'مُبلغ عنه، يحتاج توضيحاً',
    'en': 'Reported, needs detail'
  },
  'aiMode_live': {
    'fr': 'Analyse de l’IA en direct',
    'ar': 'تحليل مباشر بالذكاء الاصطناعي',
    'en': 'Live AI analysis'
  },
  'aiMode_recorded': {
    'fr': 'Réponse de l’IA enregistrée le {d}, rejouée (service indisponible)',
    'ar':
        'رد مسجل من الذكاء الاصطناعي بتاريخ {d}، أعيد تشغيله (الخدمة غير متاحة)',
    'en': 'AI answer recorded on {d}, replayed (service unavailable)',
  },
  'aiMode_mock': {
    'fr': 'Réponse de démonstration, IA non connectée',
    'ar': 'رد تجريبي، الذكاء الاصطناعي غير متصل',
    'en': 'Demo response, AI not connected',
  },
  'aiMode_fallback': {
    'fr': 'Règles par mots-clés, sans IA (service indisponible)',
    'ar': 'قواعد بالكلمات المفتاحية، بدون ذكاء اصطناعي (الخدمة غير متاحة)',
    'en': 'Keyword rules, no AI (service unavailable)',
  },
  'seenOnPhoto': {
    'fr': 'Sur la photo',
    'ar': 'في الصورة',
    'en': 'On the photo'
  },
  'unsupportedTopics': {
    'fr': 'Mentionné mais pas encore suivi par Nqder',
    'ar': 'مذكور لكن لا يتابعه Nqder بعد',
    'en': 'Mentioned but not tracked by Nqder yet',
  },
  'obs_ramp_candidate': {
    'fr': 'Rampe possible',
    'ar': 'منحدر محتمل',
    'en': 'Possible ramp'
  },
  'obs_visible_steps': {
    'fr': 'Marches visibles',
    'ar': 'درجات ظاهرة',
    'en': 'Visible steps'
  },
  'obs_reported_narrow': {
    'fr': 'Signalée étroite',
    'ar': 'أُبلغ أنه ضيق',
    'en': 'Reported narrow'
  },
  'obs_reported_present': {
    'fr': 'Signalé présent',
    'ar': 'أُبلغ عن وجوده',
    'en': 'Reported present'
  },
  'notEstablished': {
    'fr': 'Ce que l’IA ne peut pas affirmer',
    'ar': 'ما لا يستطيع الذكاء الاصطناعي تأكيده',
    'en': 'What the AI cannot confirm'
  },
  'keepFinding': {'fr': 'Correct', 'ar': 'صحيح', 'en': 'Correct'},
  'discardFinding': {'fr': 'Incorrect', 'ar': 'غير صحيح', 'en': 'Wrong'},
  'discarded': {
    'fr': 'Retiré, ne sera pas envoyé',
    'ar': 'أزيل، لن يُرسل',
    'en': 'Removed, will not be sent'
  },
  'requestsTitle': {
    'fr': 'Preuves demandées par l’IA',
    'ar': 'أدلة يطلبها الذكاء الاصطناعي',
    'en': 'Evidence the AI asks for'
  },
  'provide': {'fr': 'Fournir', 'ar': 'قدّم', 'en': 'Provide'},
  'provided': {
    'fr': 'Envoyé, en vérification',
    'ar': 'أُرسل، قيد التحقق',
    'en': 'Sent, being checked'
  },
  'submitFindings': {
    'fr': 'Envoyer pour vérification',
    'ar': 'أرسل للتحقق',
    'en': 'Send for checking'
  },
  'findingsSent': {
    'fr':
        'Observations envoyées. Elles restent des suggestions jusqu’à la vérification.',
    'ar': 'تم إرسال الملاحظات. تبقى اقتراحات حتى يتم التحقق منها.',
    'en': 'Findings sent. They stay suggestions until they are checked.',
  },
  'noFindings': {
    'fr':
        'L’IA n’a rien relevé avec certitude. Ajoutez une photo plus large ou décrivez l’accès.',
    'ar':
        'لم يرصد الذكاء الاصطناعي شيئاً مؤكداً. أضف صورة أوسع أو صف طريق الوصول.',
    'en':
        'The AI found nothing it can stand behind. Add a wider photo or describe the access.',
  },
  'kindPhoto': {'fr': 'Photo', 'ar': 'صورة', 'en': 'Photo'},
  'kindMeasurement': {'fr': 'Mesure', 'ar': 'قياس', 'en': 'Measurement'},
  'followTitle': {
    'fr': 'Ajouter une preuve',
    'ar': 'أضف دليلاً',
    'en': 'Add evidence'
  },
  'valueLabel': {
    'fr': 'Valeur mesurée',
    'ar': 'القيمة المقاسة',
    'en': 'Measured value'
  },
  'measuredOnLabel': {
    'fr': 'Date de la mesure',
    'ar': 'تاريخ القياس',
    'en': 'Date measured'
  },
  'notesLabel': {
    'fr': 'Remarques (facultatif)',
    'ar': 'ملاحظات (اختياري)',
    'en': 'Notes (optional)'
  },
  'ownerCannotVerify': {
    'fr':
        'Vous ne pouvez pas valider vos propres preuves. Un modérateur indépendant les vérifie avant tout changement public.',
    'ar':
        'لا يمكنك التحقق من أدلتك بنفسك. يراجعها مشرف مستقل قبل أي تغيير علني.',
    'en':
        'You cannot verify your own evidence. An independent moderator checks it before anything public changes.',
  },
  'submitMeasure': {
    'fr': 'Envoyer la preuve',
    'ar': 'أرسل الدليل',
    'en': 'Send evidence'
  },
  'measureSent': {
    'fr': 'Preuve envoyée. En attente d’un modérateur indépendant.',
    'ar': 'تم إرسال الدليل. في انتظار مشرف مستقل.',
    'en': 'Evidence sent. Waiting for an independent moderator.',
  },
  'valueInvalid': {
    'fr': 'Entrez une valeur entre 1 et 1000.',
    'ar': 'أدخل قيمة بين 1 و1000.',
    'en': 'Enter a value between 1 and 1000.'
  },
  'addEvidencePhoto': {
    'fr': 'Photo de la mesure (facultatif)',
    'ar': 'صورة القياس (اختياري)',
    'en': 'Photo of the measurement (optional)'
  },
  'prio_criticalBarrier': {
    'fr': 'Obstacle critique',
    'ar': 'عائق حرج',
    'en': 'Critical barrier'
  },
  'prio_criticalGap': {
    'fr': 'Preuve critique manquante',
    'ar': 'دليل حرج ناقص',
    'en': 'Critical evidence gap'
  },
  'prio_evidenceGap': {
    'fr': 'Preuve manquante',
    'ar': 'دليل ناقص',
    'en': 'Evidence gap'
  },
  'prio_preferred': {
    'fr': 'Amélioration souhaitée',
    'ar': 'تحسين مرغوب',
    'en': 'Preferred improvement'
  },
  'status_open': {'fr': 'À faire', 'ar': 'للإنجاز', 'en': 'To do'},
  'status_resubmitted': {
    'fr': 'Envoyé, en vérification',
    'ar': 'أُرسل، قيد التحقق',
    'en': 'Sent, being checked'
  },
  'status_reviewed': {'fr': 'Relu', 'ar': 'تمت المراجعة', 'en': 'Reviewed'},
  'status_resolved': {'fr': 'Vérifié', 'ar': 'محقق', 'en': 'Verified'},
  'actionLabel': {'fr': 'Action', 'ar': 'الإجراء', 'en': 'Action'},
  'evidenceNeeded': {
    'fr': 'Preuve demandée',
    'ar': 'الدليل المطلوب',
    'en': 'Evidence needed'
  },
  'referenceLabel': {'fr': 'Référence', 'ar': 'المرجع', 'en': 'Reference'},
  'referenceNote': {
    'fr':
        'Référence externe indicative, à valider. Ce n’est pas une norme algérienne.',
    'ar': 'مرجع خارجي للاسترشاد، يجب التحقق منه. ليس معياراً جزائرياً.',
    'en':
        'External reference for guidance, to be validated. Not an Algerian norm.',
  },
  'provideEvidence': {
    'fr': 'Fournir la preuve',
    'ar': 'قدّم الدليل',
    'en': 'Provide evidence'
  },
  'doneSection': {
    'fr': 'Déjà vérifié',
    'ar': 'تم التحقق منه',
    'en': 'Already verified'
  },
  'modTitle': {
    'fr': 'Preuves à vérifier',
    'ar': 'أدلة للمراجعة',
    'en': 'Evidence to check'
  },
  'modIntro': {
    'fr':
        'Vous vérifiez en modérateur indépendant. Chaque décision est enregistrée avec son motif.',
    'ar': 'أنت تراجع كمشرف مستقل. كل قرار يُسجل مع سببه.',
    'en':
        'You are checking as an independent moderator. Every decision is recorded with its reason.',
  },
  'modEmptyBody': {
    'fr':
        'Les preuves envoyées par les établissements et les visiteurs apparaîtront ici.',
    'ar': 'ستظهر هنا الأدلة التي ترسلها المؤسسات والزوار.',
    'en': 'Evidence sent by venues and visitors will appear here.',
  },
  'modEmpty': {
    'fr': 'Rien à vérifier pour l’instant.',
    'ar': 'لا شيء للمراجعة حالياً.',
    'en': 'Nothing to check right now.'
  },
  'modSignedIn': {
    'fr': 'Compte de démonstration : modérateur',
    'ar': 'حساب تجريبي: مشرف',
    'en': 'Demo account: moderator'
  },
  'submittedByOwnerOn': {
    'fr': 'Envoyé par l’établissement le {d}',
    'ar': 'أرسلته المؤسسة في {d}',
    'en': 'Sent by the venue on {d}',
  },
  'submittedByOn': {
    'fr': 'Envoyé par {w} le {d}',
    'ar': 'أرسله {w} في {d}',
    'en': 'Sent by {w} on {d}'
  },
  'approve': {'fr': 'Approuver', 'ar': 'وافق', 'en': 'Approve'},
  'reject': {'fr': 'Refuser', 'ar': 'ارفض', 'en': 'Reject'},
  'decisionReason': {
    'fr': 'Motif de la décision',
    'ar': 'سبب القرار',
    'en': 'Reason for the decision'
  },
  'reasonHint': {
    'fr': 'Ex. Mètre ruban visible sur la photo, ouverture à 90°',
    'ar': 'مثال: شريط القياس ظاهر في الصورة، الباب مفتوح بزاوية 90°',
    'en': 'E.g. Tape measure visible in the photo, door open at 90°',
  },
  'reasonRequired': {
    'fr': 'Indiquez un motif.',
    'ar': 'اذكر سبباً.',
    'en': 'Give a reason.'
  },
  'approvedMsg': {
    'fr': 'Approuvé. La fiche publique et la compatibilité sont mises à jour.',
    'ar': 'تمت الموافقة. تم تحديث صفحة المكان والملاءمة.',
    'en': 'Approved. The public page and matching are updated.',
  },
  'rejectedMsg': {
    'fr': 'Refusé. L’établissement verra le motif.',
    'ar': 'تم الرفض. سترى المؤسسة السبب.',
    'en': 'Rejected. The venue will see the reason.',
  },
  'correctedValue': {
    'fr': 'Valeur retenue',
    'ar': 'القيمة المعتمدة',
    'en': 'Value to record'
  },
  'kind_measurement': {'fr': 'Mesure', 'ar': 'قياس', 'en': 'Measurement'},
  'kind_observation': {
    'fr': 'Observation',
    'ar': 'ملاحظة',
    'en': 'Observation'
  },
  'photoAttached': {
    'fr': 'Photo jointe',
    'ar': 'صورة مرفقة',
    'en': 'Photo attached'
  },
  'reviewKind': {'fr': 'Avis', 'ar': 'رأي', 'en': 'Review'},
  'publishReview': {'fr': 'Publier', 'ar': 'نشر', 'en': 'Publish'},
  'reviewPublished': {
    'fr': 'Avis publié. Il compte maintenant dans les étoiles.',
    'ar': 'تم نشر الرأي. أصبح يُحسب في النجوم.',
    'en': 'Review published. It now counts in the stars.',
  },
  'reviewRejected': {
    'fr': 'Avis refusé.',
    'ar': 'تم رفض الرأي.',
    'en': 'Review rejected.'
  },
  'reviewReasonHint': {
    'fr': 'Ex. Avis respectueux, sans information privée',
    'ar': 'مثال: رأي محترم، بدون معلومات خاصة',
    'en': 'E.g. Respectful, no private information',
  },
  'recognitionsTitle': {
    'fr': 'Reconnaissances',
    'ar': 'الاعترافات',
    'en': 'Recognitions'
  },
  'recognitionsIntro': {
    'fr':
        'Limitée aux critères vérifiés et encore valides. Elle expire avec la preuve la plus ancienne.',
    'ar': 'تقتصر على المعايير المحققة والصالحة. تنتهي مع أقدم دليل.',
    'en':
        'Limited to checks that are verified and still valid. It expires with the oldest evidence.',
  },
  'recognitionNoneShort': {
    'fr': 'Aucune reconnaissance',
    'ar': 'لا يوجد اعتراف',
    'en': 'No recognition'
  },
  'activeUntil': {
    'fr': 'Active jusqu’au {d}',
    'ar': 'سارٍ حتى {d}',
    'en': 'Active until {d}'
  },
  'scopeLabel': {
    'fr': 'Critères inclus',
    'ar': 'المعايير المشمولة',
    'en': 'Checks included'
  },
  'eligibleNone': {
    'fr': 'Aucun critère vérifié et encore valide pour l’instant.',
    'ar': 'لا يوجد معيار محقق وصالح حالياً.',
    'en': 'No check is verified and still valid yet.',
  },
  'issueRecognition': {
    'fr': 'Délivrer la reconnaissance',
    'ar': 'منح الاعتراف',
    'en': 'Issue recognition'
  },
  'revokeRecognition': {
    'fr': 'Retirer la reconnaissance',
    'ar': 'سحب الاعتراف',
    'en': 'Revoke recognition'
  },
  'recognitionIssued': {
    'fr': 'Reconnaissance délivrée.',
    'ar': 'تم منح الاعتراف.',
    'en': 'Recognition issued.'
  },
  'recognitionRevoked': {
    'fr': 'Reconnaissance retirée.',
    'ar': 'تم سحب الاعتراف.',
    'en': 'Recognition revoked.'
  },
  'verifiedFor': {
    'fr': 'Vérifié par un modérateur : {c}',
    'ar': 'تحقق منه مشرف: {c}',
    'en': 'Checked by a moderator: {c}',
  },
  'presenceLabel': {
    'fr': 'Ce que montre la preuve',
    'ar': 'ما يُظهره الدليل',
    'en': 'What the evidence shows'
  },
  'valuePresent': {'fr': 'Présent', 'ar': 'موجود', 'en': 'Present'},
  'valueAbsent': {'fr': 'Absent', 'ar': 'غير موجود', 'en': 'Absent'},
  'presenceRequired': {
    'fr': 'Choisissez présent ou absent pour approuver.',
    'ar': 'اختر موجود أو غير موجود للموافقة.',
    'en': 'Choose present or absent to approve.',
  },
  'valueRequired': {
    'fr': 'Indiquez la valeur mesurée pour approuver.',
    'ar': 'أدخل القيمة المقاسة للموافقة.',
    'en': 'Enter the measured value to approve.',
  },
  'selfReviewError': {
    'fr': 'Vous ne pouvez pas vérifier votre propre envoi.',
    'ar': 'لا يمكنك مراجعة ما أرسلته بنفسك.',
    'en': 'You cannot review your own submission.',
  },
};
