import 'package:flutter/material.dart';

import '../auth/auth_service.dart';

import '../data/repository.dart';
import '../l10n/strings.dart';
import '../models/models.dart';

/// Current interface language. French by default, switchable everywhere.
class LocaleController extends ValueNotifier<Locale> {
  LocaleController([String lang = 'fr']) : super(Locale(lang));

  void set(String lang) {
    if (supportedLanguages.contains(lang)) value = Locale(lang);
  }
}

/// Guest access profile, kept on the device only (no account, no diagnosis).
class ProfileController extends ChangeNotifier {
  final Map<String, Need> _needs = {};

  List<Need> get needs =>
      _needs.values.where((n) => n.level != NeedLevel.none).toList();

  Need needFor(String featureId) =>
      _needs[featureId] ?? Need(featureId: featureId, level: NeedLevel.none);

  int count(NeedLevel level) =>
      _needs.values.where((n) => n.level == level).length;

  void setLevel(String featureId, NeedLevel level) {
    final current = needFor(featureId);
    _needs[featureId] = current.copyWith(
      level: level,
      clearMin: level != NeedLevel.essential,
    );
    notifyListeners();
  }

  void setMinValue(String featureId, num? value) {
    _needs[featureId] =
        needFor(featureId).copyWith(minValue: value, clearMin: value == null);
    notifyListeners();
  }

  void clear() {
    _needs.clear();
    notifyListeners();
  }
}

/// Registry data shared by every screen, loaded once at start.
class Registry {
  const Registry(
      {required this.features, required this.areas, required this.categories});
  final List<FeatureDef> features;
  final List<Area> areas;
  final List<Category> categories;

  FeatureDef feature(String id) => features.firstWhere((f) => f.id == id);
  String featureLabel(String id, String lang) {
    final f = features.where((f) => f.id == id);
    return f.isEmpty ? id : pickLang(f.first.labels, lang);
  }

  String areaLabel(String? id, String lang) {
    final a = areas.where((a) => a.id == id);
    return a.isEmpty ? '' : pickLang(a.first.labels, lang);
  }

  String categoryLabel(String? id, String lang) {
    final c = categories.where((c) => c.id == id);
    return c.isEmpty ? '' : pickLang(c.first.labels, lang);
  }
}

/// Bumped after any write (review, evidence, moderation) so open screens
/// reload what the backend now says.
class DataChanges extends ChangeNotifier {
  void bump() => notifyListeners();
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repository,
    required this.locale,
    required this.profile,
    required this.registry,
    required this.changes,
    required this.auth,
    required super.child,
  });

  final NqderRepository repository;
  final LocaleController locale;
  final ProfileController profile;
  final Registry registry;
  final DataChanges changes;
  final AuthService auth;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) =>
      repository != old.repository || registry != old.registry;
}
