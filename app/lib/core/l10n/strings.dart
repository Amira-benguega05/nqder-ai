import 'package:flutter/widgets.dart';

import '../models/models.dart';
import 'owner_strings.dart';

/// App languages. Arabic is laid out right to left by Flutter automatically.
const supportedLanguages = ['fr', 'ar', 'en'];

const languageNames = {'fr': 'Français', 'ar': 'العربية', 'en': 'English'};

/// All interface copy, in French, Arabic and English.
/// Feature, area and category labels come from the shared registry instead.
class S {
  const S(this.lang);
  final String lang;

  static S of(BuildContext context) =>
      S(Localizations.localeOf(context).languageCode);

  String _t(String key) {
    final m = _strings[key] ?? ownerStrings[key];
    return m?[lang] ?? m?['fr'] ?? key;
  }

  /// Lookup used by feature-specific string extensions.
  String tr(String key) => _t(key);

  bool has(String key) =>
      _strings.containsKey(key) || ownerStrings.containsKey(key);

  String get appName => 'Nqder AI';
  String get tagline => _t('tagline');
  String get homeSub => _t('homeSub');
  String get placesTitle => _t('placesTitle');
  String get placesSub => _t('placesSub');
  String get done => _t('done');
  String get language => _t('language');
  String get retry => _t('retry');
  String get loading => _t('loading');
  String get errorGeneric => _t('errorGeneric');
  String get fictionalNotice => _t('fictionalNotice');

  // S1 needs
  String get needsTitle => _t('needsTitle');
  String get needsIntro => _t('needsIntro');
  String get needsPrivacy => _t('needsPrivacy');
  String get levelNone => _t('levelNone');
  String get levelPreferred => _t('levelPreferred');
  String get levelEssential => _t('levelEssential');
  String get minWidthLabel => _t('minWidthLabel');
  String get minWidthHelp => _t('minWidthHelp');
  String get minWidthInvalid => _t('minWidthInvalid');
  String get findPlaces => _t('findPlaces');
  String get resetNeeds => _t('resetNeeds');
  String needsSummary(int e, int p) =>
      _t('needsSummary').replaceAll('{e}', '$e').replaceAll('{p}', '$p');
  String get quietPreferenceOnly => _t('quietPreferenceOnly');

  // S2 search
  String get searchTitle => _t('searchTitle');
  String get searchHint => _t('searchHint');
  String get searchFieldLabel => _t('searchFieldLabel');
  String get understand => _t('understand');
  String get understanding => _t('understanding');
  String get draftTitle => _t('draftTitle');
  String get draftIntro => _t('draftIntro');
  String get category => _t('category');
  String get area => _t('area');
  String get anyCategory => _t('anyCategory');
  String get anyArea => _t('anyArea');
  String get essentialNeeds => _t('essentialNeeds');
  String get preferredNeeds => _t('preferredNeeds');
  String get fromProfile => _t('fromProfile');
  String get fromProfileLocked => _t('fromProfileLocked');
  String get removeNeed => _t('removeNeed');
  String get addNeed => _t('addNeed');
  String get noneSelected => _t('noneSelected');
  String get unresolvedTitle => _t('unresolvedTitle');
  String get unresolvedBody => _t('unresolvedBody');
  String get runSearch => _t('runSearch');
  String get manualInstead => _t('manualInstead');
  String get parserFailed => _t('parserFailed');
  String get resultsTitle => _t('resultsTitle');
  String resultsCount(int n) => _t('resultsCount').replaceAll('{n}', '$n');
  String get noResults => _t('noResults');
  String get noResultsHelp => _t('noResultsHelp');
  String get groupMatches => _t('groupMatches');
  String get groupConfirm => _t('groupConfirm');
  String get groupIncompatible => _t('groupIncompatible');
  String get groupIncompatibleHelp => _t('groupIncompatibleHelp');

  // Match states
  String matchLabel(MatchState s) => switch (s) {
        MatchState.matches => _t('matchMatches'),
        MatchState.needsConfirmation => _t('matchConfirm'),
        MatchState.incompatible => _t('matchIncompatible'),
      };
  String matchExplain(MatchState s) => switch (s) {
        MatchState.matches => _t('matchMatchesExplain'),
        MatchState.needsConfirmation => _t('matchConfirmExplain'),
        MatchState.incompatible => _t('matchIncompatibleExplain'),
      };

  // Evidence states
  String stateLabel(EvidenceState s) => _t('state_${s.name}');

  /// For counts and measurements, "verified: available" reads oddly
  /// ("0 steps, available"), so say "verified".
  String stateLabelFor(FeatureDef def, EvidenceState s) =>
      def.isNumeric && s == EvidenceState.verifiedAvailable
          ? _t('state_verified')
          : stateLabel(s);

  /// List separator in the interface language.
  String get sep => lang == 'ar' ? '، ' : ', ';

  String outcomeLabel(ReasonOutcome o) => _t('outcome_${o.name}');

  /// Outcome wording that never overclaims: a preference met only by a
  /// visitor report says "reported", not "met".
  String reasonLabel(MatchReason r) =>
      r.outcome == ReasonOutcome.pass && r.state == EvidenceState.userReported
          ? _t('outcome_reportedPass')
          : outcomeLabel(r.outcome);

  String sourceLabel(String? source) => _t('source_${source ?? 'none'}');
  String methodLabel(String? m) => m == null ? '' : _t('method_$m');

  // S3 venue
  String get venueFacts => _t('venueFacts');
  String get venueFactsIntro => _t('venueFactsIntro');
  String get yourNeedsHere => _t('yourNeedsHere');
  String get community => _t('community');
  String reviewsCount(int n) => _t('reviewsCount').replaceAll('{n}', '$n');
  String get noReviews => _t('noReviews');
  String get contact => _t('contact');
  String get addReview => _t('addReview');
  String get requestInfo => _t('requestInfo');
  String get requestInfoSent => _t('requestInfoSent');
  String get checked => _t('checked');
  String get reported => _t('reported');
  String get validUntil => _t('validUntil');
  String get expired => _t('expired');
  String get measured => _t('measured');
  String get value => _t('value');
  String stepsCount(int n) => n == 0
      ? _t('stepsNone')
      : _t(n == 1 ? 'stepsOne' : 'stepsMany').replaceAll('{n}', '$n');
  String get yes => _t('yes');
  String get no => _t('no');
  String get required => _t('required');
  String get visited => _t('visited');
  String ratingOutOf(String mean) => _t('ratingOutOf').replaceAll('{m}', mean);
  String get ratingSeparate => _t('ratingSeparate');
  String get notCertification => _t('notCertification');

  // Contribution
  String get contributeTitle => _t('contributeTitle');
  String get contributeIntro => _t('contributeIntro');
  String get yourRating => _t('yourRating');
  String starLabel(int n) => _t('starLabel').replaceAll('{n}', '$n');
  String get ratingRequired => _t('ratingRequired');
  String get yourReview => _t('yourReview');
  String get yourReviewHint => _t('yourReviewHint');
  String get reviewRequired => _t('reviewRequired');
  String get visitDate => _t('visitDate');
  String get changeDate => _t('changeDate');
  String get photoOptional => _t('photoOptional');
  String get photoSection => _t('photoSection');
  String get addPhoto => _t('addPhoto');
  String get takePhoto => _t('takePhoto');
  String get chooseFromGallery => _t('chooseFromGallery');
  String get removePhoto => _t('removePhoto');
  String get consentLabel => _t('consentLabel');
  String get consentHelp => _t('consentHelp');
  String get consentRequired => _t('consentRequired');
  String get submitReview => _t('submitReview');
  String get submitting => _t('submitting');
  String get pendingTitle => _t('pendingTitle');
  String get pendingBody => _t('pendingBody');
  String get backToVenue => _t('backToVenue');
  String get statusPending => _t('statusPending');

  String section(String id) => _t('section_$id');
}

const _strings = <String, Map<String, String>>{
  'tagline': {
    'fr': 'Sachez avant d’y aller.',
    'ar': 'اعرف قبل أن تذهب.',
    'en': 'Know before you go.',
  },
  'language': {'fr': 'Langue', 'ar': 'اللغة', 'en': 'Language'},
  'retry': {'fr': 'Réessayer', 'ar': 'إعادة المحاولة', 'en': 'Try again'},
  'loading': {'fr': 'Chargement', 'ar': 'جارٍ التحميل', 'en': 'Loading'},
  'errorGeneric': {
    'fr': 'Le service ne répond pas. Vérifiez votre connexion, puis réessayez.',
    'ar': 'الخدمة لا تستجيب. تحقق من اتصالك ثم أعد المحاولة.',
    'en':
        'The service is not responding. Check your connection, then try again.',
  },
  'fictionalNotice': {
    'fr': 'Lieu fictif de démonstration',
    'ar': 'مكان وهمي للعرض',
    'en': 'Fictional demo venue',
  },
  'needsTitle': {
    'fr': 'Mes besoins d’accès',
    'ar': 'احتياجاتي للوصول',
    'en': 'My access needs'
  },
  'needsIntro': {
    'fr':
        'Indiquez ce dont vous avez besoin pour visiter un lieu. Aucun diagnostic n’est demandé.',
    'ar': 'حدد ما تحتاجه لزيارة مكان ما. لا نطلب أي تشخيص.',
    'en': 'Tell us what you need to visit a place. No diagnosis is asked.',
  },
  'needsPrivacy': {
    'fr': 'Vos choix restent sur ce téléphone.',
    'ar': 'تبقى اختياراتك على هذا الهاتف.',
    'en': 'Your choices stay on this phone.',
  },
  'levelNone': {'fr': 'Pas besoin', 'ar': 'لا أحتاج', 'en': 'Not needed'},
  'levelPreferred': {'fr': 'Souhaité', 'ar': 'مفضل', 'en': 'Preferred'},
  'levelEssential': {'fr': 'Essentiel', 'ar': 'ضروري', 'en': 'Essential'},
  'minWidthLabel': {
    'fr': 'Largeur minimale dont j’ai besoin (cm)',
    'ar': 'أقل عرض أحتاجه (سم)',
    'en': 'Minimum width I need (cm)',
  },
  'minWidthHelp': {
    'fr': 'Facultatif. Mesurez votre fauteuil ou votre aide à la marche.',
    'ar': 'اختياري. قس كرسيك أو أداة المشي.',
    'en': 'Optional. Measure your wheelchair or walking aid.',
  },
  'minWidthInvalid': {
    'fr': 'Entrez un nombre entre 50 et 150.',
    'ar': 'أدخل رقماً بين 50 و150.',
    'en': 'Enter a number between 50 and 150.',
  },
  'findPlaces': {
    'fr': 'Trouver des lieux adaptés',
    'ar': 'ابحث عن أماكن مناسبة',
    'en': 'Find suitable places'
  },
  'resetNeeds': {'fr': 'Tout effacer', 'ar': 'مسح الكل', 'en': 'Clear all'},
  'needsSummary': {
    'fr': '{e} essentiel(s), {p} souhaité(s)',
    'ar': 'ضروري: {e}، مفضل: {p}',
    'en': '{e} essential, {p} preferred',
  },
  'quietPreferenceOnly': {
    'fr':
        'Le calme peut seulement être souhaité : il dépend du jour et de l’heure.',
    'ar': 'يمكن تفضيل الهدوء فقط لأنه يتغير حسب اليوم والساعة.',
    'en': 'Quietness can only be preferred: it depends on the day and time.',
  },
  'searchTitle': {'fr': 'Rechercher', 'ar': 'البحث', 'en': 'Search'},
  'searchFieldLabel': {
    'fr': 'Décrivez le lieu que vous cherchez',
    'ar': 'صف المكان الذي تبحث عنه',
    'en': 'Describe the place you are looking for',
  },
  'searchHint': {
    'fr': 'Ex. café calme près de Didouche, sans marche',
    'ar': 'مثال: مقهى هادئ قرب ديدوش، بدون درج',
    'en': 'E.g. quiet café near Didouche, no steps',
  },
  'understand': {
    'fr': 'Analyser ma demande',
    'ar': 'حلل طلبي',
    'en': 'Read my request'
  },
  'understanding': {
    'fr': 'Analyse en cours',
    'ar': 'جارٍ التحليل',
    'en': 'Reading your request'
  },
  'draftTitle': {
    'fr': 'Vérifiez les filtres',
    'ar': 'راجع عوامل التصفية',
    'en': 'Check the filters'
  },
  'draftIntro': {
    'fr':
        'Voici ce que l’IA a compris. Modifiez si besoin avant de lancer la recherche.',
    'ar': 'هذا ما فهمه الذكاء الاصطناعي. عدّل إن لزم قبل البحث.',
    'en': 'This is what the AI understood. Edit anything before you search.',
  },
  'category': {'fr': 'Type de lieu', 'ar': 'نوع المكان', 'en': 'Type of place'},
  'area': {'fr': 'Quartier', 'ar': 'الحي', 'en': 'Area'},
  'anyCategory': {'fr': 'Tous les types', 'ar': 'كل الأنواع', 'en': 'Any type'},
  'anyArea': {'fr': 'Tous les quartiers', 'ar': 'كل الأحياء', 'en': 'Any area'},
  'essentialNeeds': {'fr': 'Essentiels', 'ar': 'ضروري', 'en': 'Essential'},
  'preferredNeeds': {'fr': 'Souhaités', 'ar': 'مفضل', 'en': 'Preferred'},
  'fromProfile': {
    'fr': 'de mon profil',
    'ar': 'من ملفي',
    'en': 'from my profile'
  },
  'fromProfileLocked': {
    'fr': 'Besoin essentiel de votre profil, toujours appliqué.',
    'ar': 'احتياج ضروري من ملفك، يطبق دائماً.',
    'en': 'Essential need from your profile, always applied.',
  },
  'removeNeed': {'fr': 'Retirer', 'ar': 'إزالة', 'en': 'Remove'},
  'addNeed': {
    'fr': 'Ajouter un besoin',
    'ar': 'أضف احتياجاً',
    'en': 'Add a need'
  },
  'noneSelected': {'fr': 'Aucun', 'ar': 'لا شيء', 'en': 'None'},
  'unresolvedTitle': {
    'fr': 'Termes non pris en compte',
    'ar': 'كلمات لم تؤخذ بعين الاعتبار',
    'en': 'Terms not used'
  },
  'unresolvedBody': {
    'fr':
        'Ces mots ne correspondent à aucun filtre disponible. Ils ne changent pas les résultats.',
    'ar': 'هذه الكلمات لا تطابق أي عامل تصفية متاح، ولا تغير النتائج.',
    'en':
        'These words do not match any available filter. They do not change the results.',
  },
  'runSearch': {
    'fr': 'Lancer la recherche',
    'ar': 'ابدأ البحث',
    'en': 'Search with these filters'
  },
  'manualInstead': {
    'fr': 'Choisir les filtres moi-même',
    'ar': 'اختر عوامل التصفية بنفسي',
    'en': 'Choose filters myself'
  },
  'parserFailed': {
    'fr':
        'La demande n’a pas pu être analysée. Choisissez les filtres ci-dessous.',
    'ar': 'تعذر تحليل الطلب. اختر عوامل التصفية أدناه.',
    'en': 'The request could not be read. Choose the filters below.',
  },
  'resultsTitle': {'fr': 'Résultats', 'ar': 'النتائج', 'en': 'Results'},
  'resultsCount': {
    'fr': '{n} lieu(x)',
    'ar': 'عدد الأماكن: {n}',
    'en': '{n} place(s)'
  },
  'noResults': {
    'fr': 'Aucun lieu dans cette zone',
    'ar': 'لا توجد أماكن في هذه المنطقة',
    'en': 'No places in this area'
  },
  'noResultsHelp': {
    'fr': 'Élargissez le quartier ou le type de lieu.',
    'ar': 'وسّع الحي أو نوع المكان.',
    'en': 'Widen the area or the type of place.',
  },
  'groupMatches': {
    'fr': 'Correspond à vos besoins documentés',
    'ar': 'يطابق احتياجاتك الموثقة',
    'en': 'Matches your documented needs'
  },
  'groupConfirm': {
    'fr': 'À confirmer',
    'ar': 'يحتاج إلى تأكيد',
    'en': 'Needs confirmation'
  },
  'groupIncompatible': {
    'fr': 'Ne répond pas à un besoin essentiel',
    'ar': 'لا يلبي احتياجاً ضرورياً',
    'en': 'Does not meet an essential need'
  },
  'groupIncompatibleHelp': {
    'fr': 'Affichés pour information, quelle que soit leur note.',
    'ar': 'معروضة للعلم فقط، مهما كان تقييمها.',
    'en': 'Shown for information, whatever their rating.',
  },
  'matchMatches': {'fr': 'Correspond', 'ar': 'مطابق', 'en': 'Matches'},
  'matchConfirm': {
    'fr': 'À confirmer',
    'ar': 'يحتاج إلى تأكيد',
    'en': 'Needs confirmation'
  },
  'matchIncompatible': {
    'fr': 'Non compatible',
    'ar': 'غير مناسب',
    'en': 'Not compatible'
  },
  'matchMatchesExplain': {
    'fr': 'Tous vos besoins essentiels sont vérifiés pour ce lieu.',
    'ar': 'تم التحقق من كل احتياجاتك الضرورية في هذا المكان.',
    'en': 'All your essential needs are verified for this place.',
  },
  'matchConfirmExplain': {
    'fr': 'Au moins un besoin essentiel n’est pas encore vérifié.',
    'ar': 'احتياج ضروري واحد على الأقل لم يتم التحقق منه بعد.',
    'en': 'At least one essential need is not verified yet.',
  },
  'matchIncompatibleExplain': {
    'fr': 'Un besoin essentiel est vérifié comme non satisfait.',
    'ar': 'تم التحقق من أن احتياجاً ضرورياً غير متوفر.',
    'en': 'An essential need is verified as not met.',
  },
  'state_unknown': {'fr': 'Inconnu', 'ar': 'غير معروف', 'en': 'Unknown'},
  'state_aiObserved': {
    'fr': 'Repéré par l’IA, à vérifier',
    'ar': 'رصده الذكاء الاصطناعي، يحتاج تحققاً',
    'en': 'Spotted by AI, not verified'
  },
  'state_userReported': {
    'fr': 'Signalé, non vérifié',
    'ar': 'مُبلغ عنه، غير محقق',
    'en': 'Reported, not verified'
  },
  'state_verifiedAvailable': {
    'fr': 'Vérifié : présent',
    'ar': 'محقق: متوفر',
    'en': 'Verified: available'
  },
  'state_verified': {'fr': 'Vérifié', 'ar': 'محقق', 'en': 'Verified'},
  'state_verifiedUnavailable': {
    'fr': 'Vérifié : absent',
    'ar': 'محقق: غير متوفر',
    'en': 'Verified: not available'
  },
  'state_conflicting': {
    'fr': 'Informations contradictoires',
    'ar': 'معلومات متعارضة',
    'en': 'Conflicting reports'
  },
  'state_stale': {
    'fr': 'Vérification expirée',
    'ar': 'انتهت صلاحية التحقق',
    'en': 'Verification expired'
  },
  'state_notApplicable': {
    'fr': 'Non applicable',
    'ar': 'لا ينطبق',
    'en': 'Not applicable'
  },
  'outcome_pass': {'fr': 'Satisfait', 'ar': 'متوفر', 'en': 'Met'},
  'outcome_fail': {'fr': 'Non satisfait', 'ar': 'غير متوفر', 'en': 'Not met'},
  'outcome_reportedPass': {
    'fr': 'Signalé par des visiteurs',
    'ar': 'أبلغ عنه زوار',
    'en': 'Reported by visitors'
  },
  'outcome_unknown': {
    'fr': 'Non confirmé',
    'ar': 'غير مؤكد',
    'en': 'Not confirmed'
  },
  'source_moderator_visit': {
    'fr': 'Visite d’un vérificateur indépendant',
    'ar': 'زيارة مدقق مستقل',
    'en': 'Independent reviewer visit'
  },
  'source_owner': {
    'fr': 'Déclaré par l’établissement',
    'ar': 'صرح به المكان',
    'en': 'Stated by the venue'
  },
  'source_citizen': {
    'fr': 'Avis d’un visiteur',
    'ar': 'رأي زائر',
    'en': 'Visitor report'
  },
  'source_ai': {
    'fr': 'Analyse IA d’une photo',
    'ar': 'تحليل صورة بالذكاء الاصطناعي',
    'en': 'AI analysis of a photo'
  },
  'source_moderator_review': {
    'fr': 'Mesure vérifiée par un modérateur indépendant',
    'ar': 'قياس تحقق منه مراجع مستقل',
    'en': 'Measurement checked by an independent moderator'
  },
  'source_none': {
    'fr': 'Aucune source',
    'ar': 'لا يوجد مصدر',
    'en': 'No source yet'
  },
  'method_visit': {
    'fr': 'constaté sur place',
    'ar': 'معاينة في المكان',
    'en': 'checked on site'
  },
  'method_tape_measure': {
    'fr': 'mesuré au mètre ruban',
    'ar': 'مقاس بشريط القياس',
    'en': 'measured with a tape'
  },
  'method_count': {
    'fr': 'compté sur place',
    'ar': 'عُدّ في المكان',
    'en': 'counted on site'
  },
  'venueFacts': {
    'fr': 'L’accès en un coup d’œil',
    'ar': 'الوصول في لمحة',
    'en': 'Access at a glance'
  },
  'venueFactsIntro': {
    'fr':
        'Touchez un élément pour voir sa source et sa date. Ce qui n’est pas vérifié est affiché comme tel.',
    'ar': 'المس عنصراً لترى مصدره وتاريخه. وما لم يتم التحقق منه يظهر كذلك.',
    'en':
        'Tap an item to see its source and date. Anything unverified is shown as such.',
  },
  'yourNeedsHere': {
    'fr': 'Vos besoins ici',
    'ar': 'احتياجاتك هنا',
    'en': 'Your needs here'
  },
  'community': {
    'fr': 'Avis des visiteurs',
    'ar': 'آراء الزوار',
    'en': 'Visitor reviews'
  },
  'reviewsCount': {'fr': '{n} avis', 'ar': '{n} رأي', 'en': '{n} reviews'},
  'noReviews': {
    'fr': 'Pas encore d’avis.',
    'ar': 'لا توجد آراء بعد.',
    'en': 'No reviews yet.'
  },
  'contact': {'fr': 'Contact', 'ar': 'الاتصال', 'en': 'Contact'},
  'addReview': {
    'fr': 'Donner mon avis',
    'ar': 'أضف رأيي',
    'en': 'Add my review'
  },
  'requestInfo': {
    'fr': 'Demander l’information',
    'ar': 'اطلب المعلومة',
    'en': 'Ask the venue'
  },
  'requestInfoSent': {
    'fr': 'Demande envoyée à l’établissement.',
    'ar': 'تم إرسال الطلب إلى المكان.',
    'en': 'Request sent to the venue.',
  },
  'checked': {'fr': 'Vérifié le', 'ar': 'تم التحقق في', 'en': 'Checked on'},
  'reported': {'fr': 'Signalé le', 'ar': 'أُبلغ عنه في', 'en': 'Reported on'},
  'validUntil': {
    'fr': 'valable jusqu’au',
    'ar': 'صالح حتى',
    'en': 'valid until'
  },
  'expired': {'fr': 'expiré le', 'ar': 'انتهى في', 'en': 'expired on'},
  'measured': {'fr': 'Mesure', 'ar': 'القياس', 'en': 'Measurement'},
  'value': {'fr': 'Valeur', 'ar': 'القيمة', 'en': 'Value'},
  'stepsNone': {'fr': 'Aucune marche', 'ar': 'لا توجد درجات', 'en': 'No steps'},
  'stepsOne': {'fr': '1 marche', 'ar': 'درجة واحدة', 'en': '1 step'},
  'stepsMany': {'fr': '{n} marches', 'ar': '{n} درجات', 'en': '{n} steps'},
  'yes': {'fr': 'Oui', 'ar': 'نعم', 'en': 'Yes'},
  'no': {'fr': 'Non', 'ar': 'لا', 'en': 'No'},
  'required': {'fr': 'requis', 'ar': 'المطلوب', 'en': 'required'},
  'visited': {'fr': 'Visite du', 'ar': 'زيارة يوم', 'en': 'Visited'},
  'ratingOutOf': {'fr': '{m} sur 5', 'ar': '{m} من 5', 'en': '{m} out of 5'},
  'ratingSeparate': {
    'fr': 'La note des visiteurs ne change jamais la compatibilité.',
    'ar': 'تقييم الزوار لا يغير أبداً مدى الملاءمة.',
    'en': 'Visitor ratings never change compatibility.',
  },
  'notCertification': {
    'fr':
        'Nqder AI n’est ni une certification d’accessibilité ni un contrôle de conformité réglementaire. Chaque information indique sa source, sa date et son état de vérification.',
    'ar':
        'Nqder AI ليس شهادة إتاحة ولا فحصًا للمطابقة مع القوانين. تُعرض كل معلومة مع مصدرها وتاريخها وحالة التحقق منها.',
    'en':
        'Nqder AI is not an accessibility certification or a legal compliance check. Every item shows its source, date and verification state.',
  },
  'contributeTitle': {
    'fr': 'Donner mon avis',
    'ar': 'أضف رأيي',
    'en': 'Add my review'
  },
  'contributeIntro': {
    'fr':
        'Racontez votre visite. Un modérateur relit chaque avis avant publication.',
    'ar': 'احكِ عن زيارتك. يراجع مشرف كل رأي قبل نشره.',
    'en':
        'Tell us about your visit. A moderator reads every review before it is published.',
  },
  'yourRating': {'fr': 'Votre note', 'ar': 'تقييمك', 'en': 'Your rating'},
  'starLabel': {
    'fr': '{n} étoile(s) sur 5',
    'ar': '{n} من 5 نجوم',
    'en': '{n} out of 5 stars'
  },
  'ratingRequired': {
    'fr': 'Choisissez une note.',
    'ar': 'اختر تقييماً.',
    'en': 'Choose a rating.'
  },
  'yourReview': {'fr': 'Votre avis', 'ar': 'رأيك', 'en': 'Your review'},
  'yourReviewHint': {
    'fr':
        'Entrée, porte, toilettes, accueil… En darja, en français ou en arabe.',
    'ar': 'المدخل، الباب، المرحاض، الاستقبال… بالدارجة أو الفرنسية أو العربية.',
    'en':
        'Entrance, door, toilet, welcome… In Darja, French, Arabic or English.',
  },
  'reviewRequired': {
    'fr': 'Écrivez quelques mots sur votre visite.',
    'ar': 'اكتب بضع كلمات عن زيارتك.',
    'en': 'Write a few words about your visit.'
  },
  'visitDate': {
    'fr': 'Date de la visite',
    'ar': 'تاريخ الزيارة',
    'en': 'Visit date'
  },
  'changeDate': {
    'fr': 'Changer la date',
    'ar': 'غيّر التاريخ',
    'en': 'Change date'
  },
  'photoOptional': {
    'fr': 'Photo (facultatif)',
    'ar': 'صورة (اختياري)',
    'en': 'Photo (optional)'
  },
  'photoSection': {
    'fr': 'Partie du lieu',
    'ar': 'جزء المكان',
    'en': 'Part of the place'
  },
  'addPhoto': {
    'fr': 'Ajouter une photo',
    'ar': 'أضف صورة',
    'en': 'Add a photo'
  },
  'takePhoto': {
    'fr': 'Prendre une photo',
    'ar': 'التقط صورة',
    'en': 'Take a photo'
  },
  'chooseFromGallery': {
    'fr': 'Choisir dans la galerie',
    'ar': 'اختر من المعرض',
    'en': 'Choose from gallery'
  },
  'removePhoto': {
    'fr': 'Retirer la photo',
    'ar': 'إزالة الصورة',
    'en': 'Remove photo'
  },
  'consentLabel': {
    'fr':
        'J’autorise Nqder AI à analyser cette photo et ce texte, et à les afficher sur la fiche du lieu après vérification.',
    'ar':
        'أوافق على أن يحلل Nqder AI هذه الصورة وهذا النص، وأن يعرضهما في صفحة المكان بعد التحقق.',
    'en':
        'I allow Nqder AI to analyse this photo and text and to show them on the venue page after verification.',
  },
  'consentHelp': {
    'fr':
        'La photo ne montre ni visage, ni plaque d’immatriculation, ni information privée. Je peux demander leur suppression à tout moment.',
    'ar':
        'لا تُظهر الصورة وجوهًا أو لوحات ترقيم أو معلومات خاصة. يمكنني طلب حذفهما في أي وقت.',
    'en':
        'The photo shows no faces, number plates or private details. I can ask for their removal at any time.',
  },
  'consentRequired': {
    'fr': 'Confirmez votre accord pour envoyer la photo, ou retirez-la.',
    'ar': 'أكد موافقتك لإرسال الصورة أو أزلها.',
    'en': 'Confirm your consent to send the photo, or remove it.',
  },
  'submitReview': {
    'fr': 'Envoyer mon avis',
    'ar': 'أرسل رأيي',
    'en': 'Send my review'
  },
  'submitting': {'fr': 'Envoi en cours', 'ar': 'جارٍ الإرسال', 'en': 'Sending'},
  'pendingTitle': {
    'fr': 'Avis envoyé',
    'ar': 'تم إرسال رأيك',
    'en': 'Review sent'
  },
  'pendingBody': {
    'fr':
        'Il sera publié après relecture par un modérateur. Les informations d’accessibilité ne changent qu’après vérification.',
    'ar': 'سينشر بعد مراجعة المشرف. لا تتغير معلومات الوصول إلا بعد التحقق.',
    'en':
        'It will be published after a moderator reads it. Accessibility facts change only after verification.',
  },
  'backToVenue': {
    'fr': 'Retour au lieu',
    'ar': 'العودة إلى المكان',
    'en': 'Back to the place'
  },
  'statusPending': {
    'fr': 'En attente de modération',
    'ar': 'في انتظار المراجعة',
    'en': 'Waiting for moderation'
  },
  'homeSub': {
    'fr': 'Vérifiez l’accès d’un lieu avant de vous déplacer.',
    'ar': 'تحقق من سهولة الوصول إلى المكان قبل أن تتنقل.',
    'en': 'Check how accessible a place is before you go.',
  },
  'placesTitle': {
    'fr': 'Lieux à Alger',
    'ar': 'أماكن في الجزائر العاصمة',
    'en': 'Places in Algiers'
  },
  'placesSub': {
    'fr': 'Lieux fictifs de démonstration, triés selon vos besoins.',
    'ar': 'أماكن وهمية للعرض، مرتبة حسب احتياجاتك.',
    'en': 'Fictional demo places, sorted by your needs.',
  },
  'done': {'fr': 'Terminé', 'ar': 'تم', 'en': 'Done'},
  'section_entrance': {'fr': 'Entrée', 'ar': 'المدخل', 'en': 'Entrance'},
  'section_interior': {'fr': 'Intérieur', 'ar': 'الداخل', 'en': 'Inside'},
  'section_wc': {'fr': 'Toilettes', 'ar': 'المرحاض', 'en': 'Toilet'},
  'section_parking': {'fr': 'Stationnement', 'ar': 'الموقف', 'en': 'Parking'},
  'section_seating': {'fr': 'Places assises', 'ar': 'المقاعد', 'en': 'Seating'},
};
