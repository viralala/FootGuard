import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../i18n/strings.dart';
import '../theme/app_theme.dart';

/// A UI language. `server` is the language code the backend understands (it only knows en / hi).
class LangOption {
  const LangOption(this.code, this.name, this.short, this.server);
  final String code, name, short, server;
}

/// App-wide state: language, theme, server address, session. Persisted in shared_preferences.
class AppState extends ChangeNotifier {
  AppState(this._prefs, this.strings) {
    final saved = _prefs.getString(_kLang);
    lang = languages.any((l) => l.code == saved) ? saved! : 'en';
    T.tight = lang != 'en';
    themeMode = (_prefs.getString(_kTheme) ?? 'dark') == 'light' ? ThemeMode.light : ThemeMode.dark;
    apiBase = _prefs.getString(_kApi) ?? defaultApiBase;
    token = _prefs.getString(_kToken);
    role = _prefs.getString(_kRole);
    userName = _prefs.getString(_kName);
    patientId = _prefs.getInt(_kPid);
    userId = _prefs.getInt(_kUid);
    api = ApiClient(() => apiBase, () => token, onUnauthorized: _onUnauthorized);
  }

  /// Supported UI languages. The backend (schemas.Lang) only accepts en / hi, so Marathi is kept
  /// client-side and mapped to Hindi (same script, widely understood in Maharashtra) for server text.
  static const languages = <LangOption>[
    LangOption('en', 'English', 'EN', 'en'),
    LangOption('hi', 'हिंदी', 'हिं', 'hi'),
    LangOption('mr', 'मराठी', 'मरा', 'hi'),
  ];

  static const defaultApiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://localhost:8000');
  static const _kLang = 'fg.lang', _kTheme = 'fg.theme', _kApi = 'fg.api', _kToken = 'fg.token';
  static const _kRole = 'fg.role', _kName = 'fg.name', _kPid = 'fg.pid', _kUid = 'fg.uid';

  final SharedPreferences _prefs;
  final Strings strings;
  late final ApiClient api;

  late String lang;
  late ThemeMode themeMode;
  late String apiBase;
  String? token;
  String? role;
  String? userName;
  int? patientId;
  int? userId;

  /// Per-session flags (not persisted).
  bool glucoseAsked = false;
  final Set<int> ticked = {};

  bool get isHindi => lang == 'hi';

  /// Devanagari UI (Hindi or Marathi).
  bool get isDeva => lang != 'en';

  /// Language code to send to the backend (never `mr`: the API would answer 422).
  String get apiLang => languages.firstWhere((l) => l.code == lang).server;

  /// Native name of the current language.
  String get langName => languages.firstWhere((l) => l.code == lang).name;
  bool get loggedIn => token != null && role != null;
  bool get isPatient => role == 'patient';
  bool get isCareTeam => role == 'doctor' || role == 'staff' || role == 'admin';

  /// Translate a dotted key in the current language.
  String t(String key) => strings.get(lang, key);

  /// Pick `{en:..., hi:...}` or `text_en`/`text_hi` style values. Marathi uses `_mr` when the backend ever sends
  /// it, otherwise the Hindi text, otherwise the server's default text.
  String pick(Map<String, dynamic>? m, String base, {String fallback = ''}) {
    if (m == null) return fallback;
    final v = lang == 'mr'
        ? (m['${base}_mr'] ?? m['${base}_hi'] ?? m[base])
        : (m['${base}_$lang'] ?? m[base]);
    return v is String ? v : fallback;
  }

  /// Pick a value from a `{en: .., hi: ..}` map (Marathi falls back to Hindi, then English).
  String? pickLang(Map<String, String> byLang) => byLang[lang] ?? (lang == 'mr' ? byLang['hi'] : null) ?? byLang['en'];

  Future<void> setLang(String l, {bool syncServer = true}) async {
    if (l == lang) return;
    if (!languages.any((x) => x.code == l)) return;
    lang = l;
    T.tight = l != 'en';
    await _prefs.setString(_kLang, l);
    notifyListeners();
    // The backend rejects anything but en / hi (422): Marathi stays a local choice.
    if (syncServer && isPatient && (l == 'en' || l == 'hi')) {
      try {
        await api.patch('/api/me/profile', {'language': l});
      } catch (_) {/* offline is fine; the UI picks text client-side */}
    }
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    await _prefs.setString(_kTheme, m == ThemeMode.light ? 'light' : 'dark');
    notifyListeners();
  }

  Future<void> setApiBase(String url) async {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    apiBase = u.isEmpty ? defaultApiBase : u;
    await _prefs.setString(_kApi, apiBase);
    notifyListeners();
  }

  /// Store a session from /api/auth/login or /register.
  Future<void> setSession(Map<String, dynamic> s) async {
    final user = (s['user'] as Map?)?.cast<String, dynamic>() ?? {};
    token = s['token'] as String?;
    role = user['role'] as String?;
    userName = user['name'] as String?;
    patientId = (s['patient_id'] as num?)?.toInt();
    userId = (user['id'] as num?)?.toInt();
    if (userId != null) await _prefs.setInt(_kUid, userId!);
    glucoseAsked = false;
    await _prefs.setString(_kToken, token ?? '');
    await _prefs.setString(_kRole, role ?? '');
    await _prefs.setString(_kName, userName ?? '');
    if (patientId != null) {
      await _prefs.setInt(_kPid, patientId!);
    } else {
      await _prefs.remove(_kPid);
    }
    final ul = user['language'];
    // Adopt the patient's saved language only if this device never picked one (an explicit choice, e.g. Marathi,
    // must survive login; the server only knows en / hi).
    if (role == 'patient' && !_prefs.containsKey(_kLang) && (ul == 'en' || ul == 'hi') && ul != apiLang) {
      await setLang(ul as String, syncServer: false);
    }
    notifyListeners();
  }

  Future<void> logout() async {
    token = null;
    role = null;
    userName = null;
    patientId = null;
    userId = null;
    glucoseAsked = false;
    for (final k in [_kToken, _kRole, _kName, _kPid, _kUid]) {
      await _prefs.remove(k);
    }
    notifyListeners();
  }

  void _onUnauthorized() {
    if (token != null) logout();
  }
}
