import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'stego/aes.dart';
import 'stego/shadow_text.dart';

/// One saved encode or decode operation. Passwords are NEVER stored, and the
/// plain-text secret is left out when the message is password protected.
class HistoryEntry {
  HistoryEntry({
    required this.id,
    required this.time,
    required this.wasEncode,
    required this.visible,
    required this.encodedText,
    this.secret,
    this.aes = false,
    this.compress = false,
    this.scatter = false,
    this.method = HideMethod.zeroWidth,
  });

  final String id;
  final DateTime time;
  final bool wasEncode;
  final String visible;
  final String encodedText;
  final String? secret;
  final bool aes;
  final bool compress;
  final bool scatter;
  final HideMethod method;

  Map<String, dynamic> toJson() => {
        'id': id,
        'time': time.toIso8601String(),
        'enc': wasEncode,
        'visible': visible,
        'encoded': encodedText,
        'secret': secret,
        'aes': aes,
        'lz': compress,
        'scatter': scatter,
        'method': method.name,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'] as String,
        time: DateTime.parse(j['time'] as String),
        wasEncode: j['enc'] as bool? ?? true,
        visible: j['visible'] as String? ?? '',
        encodedText: j['encoded'] as String? ?? '',
        secret: j['secret'] as String?,
        aes: j['aes'] as bool? ?? false,
        compress: j['lz'] as bool? ?? false,
        scatter: j['scatter'] as bool? ?? false,
        method: HideMethod.values.firstWhere(
          (m) => m.name == j['method'],
          orElse: () => HideMethod.zeroWidth,
        ),
      );
}

/// A saved set of encode options (never includes a password).
class Preset {
  const Preset({required this.name, required this.scatter, required this.compress, required this.method});

  final String name;
  final bool scatter;
  final bool compress;
  final HideMethod method;

  Map<String, dynamic> toJson() => {'name': name, 'scatter': scatter, 'compress': compress, 'method': method.name};

  factory Preset.fromJson(Map<String, dynamic> j) => Preset(
        name: j['name'] as String? ?? 'Preset',
        scatter: j['scatter'] as bool? ?? false,
        compress: j['compress'] as bool? ?? false,
        method: HideMethod.values.firstWhere(
          (m) => m.name == j['method'],
          orElse: () => HideMethod.zeroWidth,
        ),
      );
}

/// Settings, presets and the encrypted message history. Everything stays on
/// the phone: settings/presets in a small JSON file, history in an AES-256-GCM
/// encrypted file whose key lives in the Android Keystore.
class AppStore extends ChangeNotifier {
  AppStore._();

  static final AppStore i = AppStore._();

  static const _maxHistory = 100;

  /// `system`, `en` or `ar`.
  String language = 'system';
  bool light = false;
  bool sound = true;
  bool matrix = true;
  bool background = true;
  bool saveHistory = true;
  List<Preset> presets = [];
  List<HistoryEntry> history = [];

  Directory? _dir;
  Uint8List? _key;

  /// The language actually used for the UI (`en` or `ar`).
  String get lang {
    if (language == 'en' || language == 'ar') return language;
    return PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';
  }

  Future<void> load() async {
    try {
      _dir = await getApplicationDocumentsDirectory();
      final settings = File('${_dir!.path}/settings.json');
      if (await settings.exists()) {
        final j = jsonDecode(await settings.readAsString()) as Map<String, dynamic>;
        language = j['language'] as String? ?? 'system';
        light = j['light'] as bool? ?? false;
        sound = j['sound'] as bool? ?? true;
        matrix = j['matrix'] as bool? ?? true;
        background = j['background'] as bool? ?? true;
        saveHistory = j['saveHistory'] as bool? ?? true;
        presets = ((j['presets'] as List?) ?? const [])
            .map((e) => Preset.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('settings load failed: $e');
    }
    await _loadHistory();
    notifyListeners();
  }

  Future<Uint8List?> _historyKey({bool create = true}) async {
    if (_key != null) return _key;
    try {
      const storage = FlutterSecureStorage();
      final stored = await storage.read(key: 'history_key');
      if (stored != null) {
        _key = base64Decode(stored);
      } else if (create) {
        _key = randomKey();
        await storage.write(key: 'history_key', value: base64Encode(_key!));
      }
    } catch (e) {
      debugPrint('keystore unavailable: $e');
    }
    return _key;
  }

  Future<void> _loadHistory() async {
    try {
      final file = File('${_dir!.path}/history.bin');
      if (!await file.exists()) return;
      final key = await _historyKey(create: false);
      if (key == null) {
        return;
      }
      final plain = gcmOpen(key, await file.readAsBytes());
      history = (jsonDecode(utf8.decode(plain)) as List)
          .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('history load failed: $e');
    }
  }

  Future<void> _saveSettings() async {
    try {
      final file = File('${_dir!.path}/settings.json');
      await file.writeAsString(jsonEncode({
        'language': language,
        'light': light,
        'sound': sound,
        'matrix': matrix,
        'background': background,
        'saveHistory': saveHistory,
        'presets': presets.map((p) => p.toJson()).toList(),
      }));
    } catch (e) {
      debugPrint('settings save failed: $e');
    }
  }

  Future<void> _saveHistory() async {
    try {
      final key = await _historyKey();
      if (key == null || _dir == null) return;
      final sealed = gcmSeal(key, Uint8List.fromList(utf8.encode(jsonEncode(history.map((e) => e.toJson()).toList()))));
      await File('${_dir!.path}/history.bin').writeAsBytes(sealed, flush: true);
    } catch (e) {
      debugPrint('history save failed: $e');
    }
  }

  // --- settings --------------------------------------------------------------

  void update({String? language, bool? light, bool? sound, bool? matrix, bool? background, bool? saveHistory}) {
    this.language = language ?? this.language;
    this.light = light ?? this.light;
    this.sound = sound ?? this.sound;
    this.matrix = matrix ?? this.matrix;
    this.background = background ?? this.background;
    this.saveHistory = saveHistory ?? this.saveHistory;
    notifyListeners();
    _saveSettings();
  }

  void addPreset(Preset p) {
    presets = [...presets.where((e) => e.name != p.name), p];
    notifyListeners();
    _saveSettings();
  }

  void removePreset(String name) {
    presets = presets.where((e) => e.name != name).toList();
    notifyListeners();
    _saveSettings();
  }

  // --- history ---------------------------------------------------------------

  void addHistory(HistoryEntry e) {
    if (!saveHistory) return;
    history = [e, ...history.where((h) => !(h.encodedText == e.encodedText && h.wasEncode == e.wasEncode))];
    if (history.length > _maxHistory) history = history.sublist(0, _maxHistory);
    notifyListeners();
    _saveHistory();
  }

  void removeHistory(String id) {
    history = history.where((e) => e.id != id).toList();
    notifyListeners();
    _saveHistory();
  }

  void clearHistory() {
    history = [];
    notifyListeners();
    _saveHistory();
  }
}
