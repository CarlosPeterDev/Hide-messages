import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../audio.dart';
import '../cover_text.dart';
import '../incoming.dart';
import '../l10n.dart';
import '../store.dart';
import '../stego/shadow_text.dart';
import 'background.dart';
import 'gauge.dart';
import 'pages.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Tab { encode, decode, test }

/// What the "Extracted secret message" box is currently showing.
class _HiddenView {
  const _HiddenView(this.text, {this.color, this.placeholder = false, this.revealed = false});

  const _HiddenView.placeholder(String text) : this(text, placeholder: true);

  final String text;
  final Color? color;
  final bool placeholder;
  final bool revealed;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _matrixChars = 'アイウエオカキクケコサシスセソタチツテトナニヌネノ01█▓▒░■□';
  static const _pwChars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%*-_';
  static const _testVisible = 'ShadowText test message';
  static const _testSecret = 'OK';

  final _store = AppStore.i;

  _Tab _tab = _Tab.encode;

  // Encode ---------------------------------------------------------------------
  final _visibleCtl = TextEditingController();
  final _hiddenCtl = TextEditingController();
  final _encPassCtl = TextEditingController();
  bool _scatter = false;
  bool _compress = false;
  HideMethod _method = HideMethod.zeroWidth;
  bool _encoding = false;
  String _lastEncoded = '';
  int _statVisible = 0;
  int _statHidden = 0;
  int _statBytes = 0;
  double _gaugeRatio = 0;
  bool _showCharMap = false;
  String _mapVisible = '';

  // Decode ---------------------------------------------------------------------
  final _encodedCtl = TextEditingController();
  final _decPassCtl = TextEditingController();
  int _prevEncodedLength = 0;
  bool _decoding = false;
  bool _xray = false;
  String? _decodeVisible;
  _HiddenView _hiddenView = _HiddenView.placeholder(tr('ph_hidden'));
  bool _decodeStatsVisible = false;
  int _statInvisible = 0;
  String _statStatus = '–';
  Color _statStatusColor = Neon.green;
  int _revealToken = 0;

  // Test -----------------------------------------------------------------------
  HideMethod _testMethod = HideMethod.zeroWidth;
  String? _testResult;
  Color _testColor = Neon.green;

  // Misc -----------------------------------------------------------------------
  String _toastMsg = '';
  bool _toastVisible = false;
  bool _toastPink = false;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    Sfx.instance.init();
    IncomingText.listen(_onIncoming);
    IncomingText.initial().then((t) {
      if (t != null && t.isNotEmpty) _onIncoming(t);
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    for (final c in [_visibleCtl, _hiddenCtl, _encPassCtl, _encodedCtl, _decPassCtl]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  void _toast(String msg, {bool pink = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMsg = msg;
      _toastPink = pink;
      _toastVisible = true;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toastVisible = false);
    });
  }

  void _switchTab(_Tab tab) {
    if (tab == _tab) return;
    FocusScope.of(context).unfocus();
    setState(() => _tab = tab);
  }

  int _codePoints(String s) => s.runes.length;

  /// Text received from another app (Share sheet or "Decode with ShadowText").
  void _onIncoming(String text) {
    if (!mounted) return;
    _loadIntoDecode(text);
    _toast(tr('t_received'));
  }

  void _loadIntoDecode(String text) {
    setState(() => _tab = _Tab.decode);
    _encodedCtl.text = text;
    _prevEncodedLength = text.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _decode();
    });
  }

  // ---------------------------------------------------------------------------
  // Encode
  // ---------------------------------------------------------------------------

  void _suggestCover() {
    final n = utf8.encode(_hiddenCtl.text).length;
    _visibleCtl.text = suggestCover(secretBytes: n == 0 ? 40 : n, arabic: _store.lang == 'ar');
    setState(() {});
  }

  void _generatePassword() {
    final rnd = math.Random.secure();
    _encPassCtl.text = List.generate(16, (_) => _pwChars[rnd.nextInt(_pwChars.length)]).join();
    _toast(tr('t_pw_generated'));
  }

  Future<void> _encode() async {
    final hidden = _hiddenCtl.text;
    final password = _encPassCtl.text;

    if (hidden.trim().isEmpty) {
      _toast(tr('t_enter_secret'), pink: true);
      return;
    }

    var usedSuggestion = false;
    if (_visibleCtl.text.trim().isEmpty) {
      _visibleCtl.text = suggestCover(secretBytes: utf8.encode(hidden).length, arabic: _store.lang == 'ar');
      usedSuggestion = true;
    }
    final visible = _visibleCtl.text;

    FocusScope.of(context).unfocus();
    setState(() => _encoding = true);
    try {
      final encoded = await encodeMessage(
        visible: visible,
        hidden: hidden,
        password: password,
        compress: _compress,
        scatter: _scatter,
        method: _method,
      );
      if (!mounted) return;

      final hiddenBytes = utf8.encode(hidden).length;
      final visibleBytes = utf8.encode(visible).length;
      setState(() {
        _lastEncoded = encoded;
        _mapVisible = visible;
        _statVisible = _codePoints(visible);
        _statHidden = _codePoints(hidden);
        _statBytes = utf8.encode(encoded).length;
        _gaugeRatio = hiddenBytes / math.max(1, visibleBytes);
        _showCharMap = false;
      });
      _store.addHistory(HistoryEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        time: DateTime.now(),
        wasEncode: true,
        visible: visible,
        encodedText: encoded,
        secret: password.isEmpty ? hidden : null,
        aes: password.isNotEmpty,
        compress: _compress,
        scatter: _scatter,
        method: _method,
      ));
      Sfx.instance.encode();
      HapticFeedback.mediumImpact();
      _toast(usedSuggestion
          ? tr('t_cover_used')
          : password.isNotEmpty
              ? tr('t_encoded_aes')
              : tr('t_encoded'));
    } catch (e) {
      if (mounted) _toast('⚠ ${e.toString()}', pink: true);
    } finally {
      if (mounted) setState(() => _encoding = false);
    }
  }

  void _clearEncode() {
    _visibleCtl.clear();
    _hiddenCtl.clear();
    _encPassCtl.clear();
    setState(() {
      _lastEncoded = '';
      _mapVisible = '';
      _showCharMap = false;
    });
  }

  Future<void> _copyEncoded() async {
    if (_lastEncoded.isEmpty) {
      _toast(tr('t_nothing_copy'), pink: true);
      return;
    }
    await Clipboard.setData(ClipboardData(text: _lastEncoded));
    if (mounted) _toast(tr('t_copied'));
  }

  Future<void> _shareEncoded() async {
    if (_lastEncoded.isEmpty) {
      _toast(tr('t_nothing_share'), pink: true);
      return;
    }
    try {
      await Share.share(_lastEncoded);
    } catch (e) {
      if (mounted) _toast(tr('t_share_fail'), pink: true);
    }
  }

  Future<void> _saveEncoded() async {
    if (_lastEncoded.isEmpty) {
      _toast(tr('t_nothing_save'), pink: true);
      return;
    }
    final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final fileName = 'hidden-message-$stamp.txt';
    final bytes = Uint8List.fromList(utf8.encode(_lastEncoded));
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: tr('btn_save'),
        fileName: fileName,
        bytes: bytes,
        type: FileType.custom,
        allowedExtensions: const ['txt'],
      );
      if (!mounted) return;
      if (path != null) _toast(tr('t_saved'));
    } catch (e) {
      if (mounted) _toast(tr('t_save_fail'), pink: true);
    }
  }

  Future<void> _showQr() async {
    if (_lastEncoded.isEmpty) return;
    final valid = QrValidator.validate(
      data: _lastEncoded,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.L,
    );
    if (!valid.isValid) {
      _toast(tr('qr_too_big'), pink: true);
      return;
    }
    Widget qr = Container(
      color: Colors.white,
      padding: const EdgeInsets.all(12),
      child: QrImageView(
        data: _lastEncoded,
        version: QrVersions.auto,
        size: 260,
        backgroundColor: Colors.white,
        errorCorrectionLevel: QrErrorCorrectLevel.L,
      ),
    );
    // Undo the light-theme colour filter so the code keeps black on white.
    if (_store.light) qr = ColorFiltered(colorFilter: lightFilter, child: qr);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Neon.bgCard,
        title: Text(tr('qr_title').toUpperCase(), style: Neon.display(size: 13, letterSpacing: 3)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              qr,
              const SizedBox(height: 14),
              Text(tr('qr_hint'), style: Neon.mono(size: 11, color: Neon.textDim)),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('close'), style: Neon.mono(color: Neon.cyan)))],
      ),
    );
  }

  Future<void> _savePreset() async {
    final ctl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Neon.bgCard,
        title: Text(tr('save_preset').toUpperCase(), style: Neon.display(size: 12, letterSpacing: 3)),
        content: NeonTextField(controller: ctl, hint: tr('preset_name'), singleLine: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'), style: Neon.mono(color: Neon.textDim))),
          TextButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: Text(tr('save'), style: Neon.mono(color: Neon.cyan))),
        ],
      ),
    );
    ctl.dispose();
    if (name == null || name.isEmpty) return;
    _store.addPreset(Preset(name: name, scatter: _scatter, compress: _compress, method: _method));
    if (mounted) _toast(tr('t_preset_saved'));
  }

  void _applyPreset(Preset p) {
    HapticFeedback.selectionClick();
    setState(() {
      _scatter = p.scatter;
      _compress = p.compress;
      _method = p.method;
    });
  }

  // ---------------------------------------------------------------------------
  // Decode
  // ---------------------------------------------------------------------------

  void _onEncodedChanged(String value) {
    Sfx.instance.tick();
    // A jump of more than one character in a single edit is a paste: decode
    // right away, like the web version did.
    final jumped = value.length - _prevEncodedLength > 1;
    _prevEncodedLength = value.length;
    if (_xray) setState(() {});
    if (jumped) {
      Future.delayed(const Duration(milliseconds: 80), () {
        if (mounted && _encodedCtl.text == value) _decode();
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) {
      if (mounted) _toast(tr('t_clip_empty'), pink: true);
      return;
    }
    if (mounted) _loadIntoDecode(text);
  }

  Future<void> _importFile() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['txt'],
        withData: true,
      );
      final bytes = res?.files.single.bytes;
      if (bytes == null) return;
      // A leading U+FEFF is our start marker when the cover text is empty, but
      // the UTF-8 decoder would swallow it as a BOM, so shield it with a space.
      final text = utf8.decode([0x20, ...bytes], allowMalformed: true).substring(1);
      if (mounted) _loadIntoDecode(text);
    } catch (e) {
      if (mounted) _toast(tr('t_read_fail'), pink: true);
    }
  }

  Future<void> _decode() async {
    final input = _encodedCtl.text;
    final password = _decPassCtl.text;
    if (input.isEmpty) {
      _toast(tr('t_paste_some'), pink: true);
      return;
    }
    if (_decoding) return;

    FocusScope.of(context).unfocus();
    final token = ++_revealToken;
    setState(() {
      _decoding = true;
      _hiddenView = const _HiddenView('');
    });

    try {
      final result = await decodeMessage(input, password: password);
      if (!mounted || token != _revealToken) return;

      setState(() {
        _decodeVisible = result.visible;
        _statInvisible = result.count;
        _decodeStatsVisible = true;
      });

      void show(String msgKey, String statusKey, Color color) {
        setState(() {
          _hiddenView = _HiddenView(tr(msgKey), color: color);
          _statStatus = tr(statusKey);
          _statStatusColor = color;
        });
      }

      switch (result.error) {
        case DecodeError.passwordRequired:
          show('msg_locked', 'st_locked', Neon.yellow);
          return;
        case DecodeError.wrongPassword:
          show('msg_wrong', 'st_wrong', Neon.pink);
          HapticFeedback.heavyImpact();
          return;
        case DecodeError.damaged:
          show('msg_damaged', 'st_damaged', Neon.yellow);
          HapticFeedback.heavyImpact();
          return;
        case DecodeError.decodeFailed:
          show('msg_error', 'st_error', Neon.pink);
          return;
        case null:
          break;
      }

      final hidden = result.hidden;
      if (hidden != null && hidden.isNotEmpty) {
        if (_store.matrix) {
          await _matrixReveal(hidden, token);
        } else {
          setState(() => _hiddenView = _HiddenView(hidden, color: Neon.green, revealed: true));
        }
        if (!mounted || token != _revealToken) return;
        var status = tr('st_found');
        if (result.isEncrypted) status += ' · 🔓 AES';
        if (result.isCompressed) status += ' · 📦 LZ';
        setState(() {
          _statStatus = status;
          _statStatusColor = Neon.green;
        });
        _store.addHistory(HistoryEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          time: DateTime.now(),
          wasEncode: false,
          visible: result.visible,
          encodedText: input,
          secret: result.isEncrypted ? null : hidden,
          aes: result.isEncrypted,
          compress: result.isCompressed,
        ));
        Sfx.instance.decodeSuccess();
        HapticFeedback.lightImpact();
        _toast(tr('t_revealed'));
      } else if (result.count > 0) {
        show('msg_partial', 'st_partial', Neon.pink);
      } else {
        setState(() {
          _hiddenView = _HiddenView.placeholder(tr('no_hidden'));
          _statStatus = tr('st_clean');
          _statStatusColor = Neon.cyan;
        });
      }
    } catch (e) {
      if (mounted) _toast('⚠ $e', pink: true);
    } finally {
      if (mounted) setState(() => _decoding = false);
    }
  }

  /// Scrambled "decryption" animation that settles on [finalText].
  Future<void> _matrixReveal(String finalText, int token) async {
    final runes = finalText.runes.toList();
    final shown = runes.length > 300 ? runes.sublist(0, 300) : runes;
    final display = shown.length < runes.length ? '${String.fromCharCodes(shown)}…' : finalText;
    final displayRunes = display.runes.toList();
    final rnd = math.Random();
    const steps = 22;

    for (var step = 0; step <= steps; step++) {
      await Future<void>.delayed(const Duration(milliseconds: 900 ~/ steps));
      if (!mounted || token != _revealToken) return;
      final prog = step / steps;
      final out = StringBuffer();
      for (var i = 0; i < displayRunes.length; i++) {
        final r = displayRunes[i];
        final keep = i / displayRunes.length < prog - 0.05 || rnd.nextDouble() < prog * prog;
        if (keep || r == 0x0A || r == 0x20) {
          out.writeCharCode(r);
        } else {
          out.write(_matrixChars[rnd.nextInt(_matrixChars.length)]);
        }
      }
      setState(() => _hiddenView = _HiddenView(out.toString(), color: Neon.green));
    }
    if (!mounted || token != _revealToken) return;
    setState(() => _hiddenView = _HiddenView(finalText, color: Neon.green, revealed: true));
  }

  void _clearDecode() {
    _revealToken++;
    _encodedCtl.clear();
    _decPassCtl.clear();
    _prevEncodedLength = 0;
    setState(() {
      _decodeVisible = null;
      _hiddenView = _HiddenView.placeholder(tr('ph_hidden'));
      _decodeStatsVisible = false;
      _xray = false;
    });
  }

  Future<void> _copyRevealed() async {
    if (!_hiddenView.revealed) return;
    await Clipboard.setData(ClipboardData(text: _hiddenView.text));
    if (mounted) _toast(tr('t_secret_copied'));
  }

  void _toggleXray() {
    if (_xray) {
      setState(() => _xray = false);
      return;
    }
    if (_encodedCtl.text.isEmpty) {
      _toast(tr('t_no_xray'), pink: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _xray = true);
  }

  // ---------------------------------------------------------------------------
  // Test
  // ---------------------------------------------------------------------------

  int _invisibleCount(String s) =>
      s.runes.where((r) => isZeroWidthRune(r) || variationByte(r) != null).length;

  Future<String> _testMessage() =>
      encodeMessage(visible: _testVisible, hidden: _testSecret, method: _testMethod);

  Future<void> _createTest() async {
    final msg = await _testMessage();
    await Clipboard.setData(ClipboardData(text: msg));
    if (!mounted) return;
    setState(() => _testResult = null);
    _toast(tr('test_created'));
  }

  Future<void> _checkTest() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    final expected = _invisibleCount(await _testMessage());
    final result = await decodeMessage(text);
    if (!mounted) return;

    String msg;
    Color color;
    if (!text.contains('ShadowText test')) {
      msg = tr('test_not');
      color = Neon.pink;
    } else if (result.hidden == _testSecret) {
      msg = tr('test_ok');
      color = Neon.green;
    } else {
      final survived = _invisibleCount(text);
      if (survived == 0) {
        msg = tr('test_stripped');
        color = Neon.pink;
      } else {
        msg = tr('test_damaged', {'n': '$survived', 'm': '$expected'});
        color = Neon.yellow;
      }
    }
    setState(() {
      _testResult = msg;
      _testColor = color;
    });
  }

  // ---------------------------------------------------------------------------
  // Navigation to other pages
  // ---------------------------------------------------------------------------

  Future<void> _openHistory() async {
    final entry = await Navigator.of(context).push<HistoryEntry>(
      MaterialPageRoute(builder: (_) => const HistoryPage()),
    );
    if (entry != null && mounted) _loadIntoDecode(entry.encodedText);
  }

  void _openSettings() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        Sfx.instance.enabled = _store.sound;
        return Scaffold(
          backgroundColor: Neon.bgDark,
          body: Stack(
            children: [
              Positioned.fill(child: CyberBackground(animate: _store.background)),
              SafeArea(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 60),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Column(
                        children: [
                          _buildHeader(),
                          const SizedBox(height: 34),
                          _buildTabs(),
                          const SizedBox(height: 24),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
                            child: KeyedSubtree(
                              key: ValueKey(_tab),
                              child: switch (_tab) {
                                _Tab.encode => _buildEncodeCard(),
                                _Tab.decode => _buildDecodeCard(),
                                _Tab.test => _buildTestCard(),
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _buildToast(),
            ],
          ),
        );
      },
    );
  }

  Widget _headerIcon(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsetsDirectional.only(start: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Neon.cyan.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Neon.borderDim),
        ),
        child: Icon(icon, size: 18, color: Neon.cyan),
      ),
    );
  }

  Widget _buildHeader() {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                const SizedBox(height: 34),
                Text(
                  tr('logo'),
                  textAlign: TextAlign.center,
                  style: Neon.mono(size: 10, color: Neon.textDim, letterSpacing: 3),
                ),
                const SizedBox(height: 14),
                const GradientText(
                  'SHADOWTEXT',
                  style: TextStyle(
                    fontFamily: Neon.fontDisplay,
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    fontVariations: [FontVariation('wght', 900)],
                    letterSpacing: 3,
                  ),
                  colors: [Neon.cyan, Neon.pink, Neon.purple],
                ),
                const SizedBox(height: 14),
                Text(
                  tr('tagline'),
                  textAlign: TextAlign.center,
                  style: Neon.mono(size: 11, color: Neon.textDim, letterSpacing: 2),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 90,
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Colors.transparent, Neon.cyan]),
                        boxShadow: [BoxShadow(color: Neon.cyan.withValues(alpha: 0.6), blurRadius: 8)],
                      ),
                    ),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: BlinkingDot()),
                    Container(
                      width: 90,
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Neon.cyan, Colors.transparent]),
                        boxShadow: [BoxShadow(color: Neon.cyan.withValues(alpha: 0.6), blurRadius: 8)],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Chip0(
                  color: Neon.pink,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Neon.pink),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          tr('badge'),
                          style: Neon.display(size: 9, color: Neon.pink, letterSpacing: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: Row(
            children: [
              _headerIcon(Icons.history_rounded, _openHistory),
              _headerIcon(Icons.settings_rounded, _openSettings),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabs() {
    Widget button(_Tab tab, String label) {
      final active = _tab == tab;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _switchTab(tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: Neon.display(
                  size: 12,
                  color: active ? Neon.cyan : Neon.textDim,
                  letterSpacing: 2,
                  shadows: active ? Neon.textGlow(Neon.cyan) : null,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        ),
      );
    }

    final index = _tab.index;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Neon.borderDim),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOutCubic,
              alignment: AlignmentDirectional(index - 1.0, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(
                      colors: [Neon.cyan.withValues(alpha: 0.10), Neon.pink.withValues(alpha: 0.10)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(children: [
            button(_Tab.encode, '⬡ ${tr('tab_encode')}'),
            button(_Tab.decode, '⬡ ${tr('tab_decode')}'),
            button(_Tab.test, '⬡ ${tr('tab_test')}'),
          ]),
        ],
      ),
    );
  }

  // ----- Encode card ---------------------------------------------------------

  Widget _buildEncodeCard() {
    return NeonCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            tr('visible_text'),
            trailing: GestureDetector(
              onTap: _suggestCover,
              child: Text('✨ ${tr('suggest')}', style: Neon.mono(size: 12, color: Neon.green)),
            ),
          ),
          NeonTextField(
            controller: _visibleCtl,
            hint: tr('hint_visible'),
            onChanged: (_) => Sfx.instance.tick(),
          ),
          const SizedBox(height: 22),
          SectionLabel(tr('secret_message')),
          NeonTextField(
            controller: _hiddenCtl,
            hint: tr('hint_secret'),
            private: true,
            onChanged: (_) {
              Sfx.instance.tick();
            },
          ),
          const SizedBox(height: 22),
          _buildOptions(),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              NeonButton(label: '⬡ ${tr('btn_encode')}', busy: _encoding, onPressed: _encode),
              NeonButton(label: '✕ ${tr('btn_clear')}', style: NeonButtonStyle.pink, onPressed: _clearEncode),
            ],
          ),
          const SizedBox(height: 28),
          SectionLabel(tr('encoded_output')),
          OutputBox(
            glow: _lastEncoded.isEmpty ? null : Neon.cyan,
            child: _lastEncoded.isEmpty
                ? Placeholder0(tr('ph_output'))
                : _RevealText(
                    key: ValueKey(_lastEncoded.hashCode),
                    text: _lastEncoded,
                    style: Neon.mono(size: 14, height: 1.7),
                  ),
          ),
          if (_lastEncoded.isNotEmpty) ...[
            SuspicionGauge(ratio: _gaugeRatio),
            const SizedBox(height: 14),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                StatItem(label: tr('stat_visible'), value: '$_statVisible'),
                StatItem(label: tr('stat_hidden'), value: '$_statHidden', color: Neon.pink),
                StatItem(label: tr('stat_bytes'), value: '$_statBytes', color: Neon.purple),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                NeonButton(label: '⬡ ${tr('btn_copy')}', small: true, style: NeonButtonStyle.green, onPressed: _copyEncoded),
                NeonButton(label: '⤴ ${tr('btn_share')}', small: true, onPressed: _shareEncoded),
                NeonButton(label: '⬇ ${tr('btn_save')}', small: true, onPressed: _saveEncoded),
                NeonButton(label: '▦ ${tr('btn_qr')}', small: true, onPressed: _showQr),
                NeonButton(
                  label: _showCharMap ? '⬡ ${tr('btn_hide_map')}' : '⬡ ${tr('btn_charmap')}',
                  small: true,
                  onPressed: () => setState(() => _showCharMap = !_showCharMap),
                ),
              ],
            ),
            if (_showCharMap) _buildCharMap(),
          ],
        ],
      ),
    );
  }

  Widget _buildOptions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Neon.borderDim),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 28,
            runSpacing: 16,
            children: [
              NeonToggle(label: tr('opt_scatter_name'), caption: tr('opt_scatter'), value: _scatter, onChanged: (v) => setState(() => _scatter = v)),
              NeonToggle(label: 'LZString', caption: tr('opt_compress'), value: _compress, onChanged: (v) => setState(() => _compress = v)),
            ],
          ),
          const SizedBox(height: 18),
          Text(tr('opt_method').toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
          const SizedBox(height: 8),
          ChoiceRow<HideMethod>(
            value: _method,
            options: [(HideMethod.zeroWidth, tr('method_zw')), (HideMethod.variation, tr('method_vs'))],
            onChanged: (v) => setState(() => _method = v),
          ),
          const SizedBox(height: 18),
          Text(tr('presets').toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final p in _store.presets)
                GestureDetector(
                  onTap: () => _applyPreset(p),
                  onLongPress: () {
                    HapticFeedback.mediumImpact();
                    _store.removePreset(p.name);
                  },
                  child: Chip0(color: Neon.purple, child: Text(p.name, style: Neon.mono(size: 12, color: Neon.purple))),
                ),
              GestureDetector(
                onTap: _savePreset,
                child: Chip0(color: Neon.green, child: Text('＋ ${tr('save_preset')}', style: Neon.mono(size: 12, color: Neon.green))),
              ),
            ],
          ),
          if (_store.presets.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tr('hold_delete'), style: Neon.mono(size: 10, color: Neon.textDim)),
          ],
          const SizedBox(height: 18),
          Text(tr('pw_optional').toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
          const SizedBox(height: 6),
          PasswordField(
            controller: _encPassCtl,
            hint: tr('hint_pw_empty'),
            showMeter: true,
            onGenerate: _generatePassword,
            onChanged: (_) => Sfx.instance.tick(),
          ),
        ],
      ),
    );
  }

  Widget _buildCharMap() {
    final visibleChars = _mapVisible.runes.take(14).toList();
    String hex(int cp) => cp.toRadixString(16).toUpperCase().padLeft(4, '0');
    final hiddenChips = _method == HideMethod.zeroWidth
        ? const [
            ('★', 'MARKER', 'FEFF'),
            ('0', '0 BIT', '200B'),
            ('1', '1 BIT', '200C'),
            ('|', 'DELIM', '200D'),
          ]
        : const [
            ('S', 'MAGIC "ST"', 'FE00+'),
            ('0-15', 'BYTE 0-15', 'FE00-FE0F'),
            ('16-255', 'BYTE 16-255', 'E0100-E01EF'),
          ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Neon.borderDim),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final cp in visibleChars)
            Chip0(
              color: Neon.cyan,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(cp == 0x20 ? '·' : String.fromCharCode(cp), style: Neon.mono(size: 11)),
                  const SizedBox(width: 5),
                  Text('U+${hex(cp)}', style: Neon.mono(size: 9, color: Neon.cyan.withValues(alpha: 0.5))),
                ],
              ),
            ),
          if (visibleChars.isNotEmpty)
            Container(width: double.infinity, height: 1, margin: const EdgeInsets.symmetric(vertical: 4), color: Neon.borderDim),
          for (final (sym, name, code) in hiddenChips)
            Chip0(
              color: Neon.pink,
              child: Text('$sym  $name U+$code', style: Neon.mono(size: 10, color: Neon.pink)),
            ),
        ],
      ),
    );
  }

  // ----- Decode card ---------------------------------------------------------

  Widget _buildDecodeCard() {
    final xrayText = _xray ? _encodedCtl.text : '';
    return NeonCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            tr('paste_label'),
            trailing: Text(tr('auto_decodes'), style: Neon.mono(size: 8, color: Neon.green)),
          ),
          NeonTextField(
            controller: _encodedCtl,
            hint: tr('hint_paste'),
            minLines: 5,
            onChanged: _onEncodedChanged,
          ),
          const SizedBox(height: 22),
          SectionLabel(tr('pw_if')),
          PasswordField(
            controller: _decPassCtl,
            hint: tr('hint_dec_pw'),
            onChanged: (_) => Sfx.instance.tick(),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              NeonButton(label: '⬡ ${tr('btn_decode')}', busy: _decoding, onPressed: _decode),
              NeonButton(label: '⎘ ${tr('btn_paste')}', small: true, style: NeonButtonStyle.green, onPressed: _pasteFromClipboard),
              NeonButton(label: '⬆ ${tr('btn_import')}', small: true, onPressed: _importFile),
              NeonButton(
                label: _xray ? '⬡ ${tr('btn_close_xray')}' : '⬡ ${tr('btn_xray')}',
                small: true,
                style: NeonButtonStyle.yellow,
                onPressed: _toggleXray,
              ),
              NeonButton(label: '✕ ${tr('btn_clear')}', small: true, style: NeonButtonStyle.pink, onPressed: _clearDecode),
            ],
          ),
          if (_xray) _buildXray(xrayText),
          const SizedBox(height: 24),
          SectionLabel(tr('visible_text')),
          OutputBox(
            glow: Neon.cyan,
            child: (_decodeVisible == null)
                ? Placeholder0(tr('ph_visible'))
                : _decodeVisible!.isEmpty
                    ? Placeholder0(tr('no_visible'))
                    : SelectableText(_decodeVisible!, style: Neon.mono(size: 14, height: 1.7)),
          ),
          const SizedBox(height: 18),
          SectionLabel(tr('extracted')),
          OutputBox(
            glow: Neon.green,
            child: _hiddenView.placeholder
                ? Placeholder0(_hiddenView.text)
                : (_hiddenView.revealed
                    ? SelectableText(
                        _hiddenView.text,
                        style: Neon.mono(size: 14, height: 1.7, color: Neon.green, shadows: Neon.textGlow(Neon.green)),
                      )
                    : Text(
                        _hiddenView.text,
                        style: Neon.mono(
                          size: 14,
                          height: 1.7,
                          color: _hiddenView.color ?? Neon.green,
                          shadows: _hiddenView.color == Neon.green ? Neon.textGlow(Neon.green) : null,
                        ),
                      )),
          ),
          if (_hiddenView.revealed) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: NeonButton(label: '⬡ ${tr('copy_secret')}', small: true, style: NeonButtonStyle.green, onPressed: _copyRevealed),
            ),
          ],
          if (_decodeStatsVisible) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                StatItem(label: tr('stat_invisible'), value: '$_statInvisible'),
                StatItem(label: tr('stat_status'), value: _statStatus, color: _statStatusColor),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildXray(String text) {
    final spans = <InlineSpan>[];
    final run = StringBuffer();
    String? runKind;

    void flush() {
      final kind = runKind;
      if (kind == null) return;
      final s = run.toString();
      run.clear();
      switch (kind) {
        case 'zws':
          spans.add(TextSpan(
            text: s,
            style: Neon.mono(size: 11, color: Neon.yellow, shadows: [const Shadow(color: Neon.yellow, blurRadius: 6)]),
          ));
        case 'zw0':
          spans.add(TextSpan(text: s, style: Neon.mono(size: 9, color: Neon.pink.withValues(alpha: 0.6))));
        case 'zw1':
          spans.add(TextSpan(
            text: s,
            style: Neon.mono(size: 9, color: Neon.pink, shadows: [const Shadow(color: Neon.pink, blurRadius: 4)]),
          ));
        case 'zwd':
          spans.add(TextSpan(text: s, style: Neon.mono(size: 9, color: Neon.cyan.withValues(alpha: 0.3))));
        case 'vs':
          spans.add(TextSpan(
            text: s,
            style: Neon.mono(size: 10, color: Neon.purple, shadows: [const Shadow(color: Neon.purple, blurRadius: 4)]),
          ));
        default:
          spans.add(TextSpan(text: s, style: Neon.mono(size: 13, color: Neon.cyan, height: 2)));
      }
      runKind = null;
    }

    void add(String kind, String ch) {
      if (runKind != kind) flush();
      runKind = kind;
      run.write(ch);
    }

    for (final rune in text.runes) {
      switch (rune) {
        case 0xFEFF:
          add('zws', '★');
        case 0x200B:
          add('zw0', '0');
        case 0x200C:
          add('zw1', '1');
        case 0x200D:
          add('zwd', '|');
        default:
          if (variationByte(rune) != null) {
            add('vs', '◆');
          } else {
            add('vis', String.fromCharCode(rune));
          }
      }
    }
    flush();

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 220),
      margin: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Neon.yellow.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: Neon.yellow.withValues(alpha: 0.05), blurRadius: 20)],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Text.rich(TextSpan(children: spans)),
      ),
    );
  }

  // ----- Test card -----------------------------------------------------------

  Widget _buildTestCard() {
    return NeonCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(tr('test_title')),
          Text(tr('test_intro'), style: Neon.mono(size: 13)),
          const SizedBox(height: 14),
          for (final k in const ['test_step1', 'test_step2', 'test_step3'])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(tr(k), style: Neon.mono(size: 13, color: Neon.textDim)),
            ),
          const SizedBox(height: 14),
          Text(tr('opt_method').toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
          const SizedBox(height: 8),
          ChoiceRow<HideMethod>(
            value: _testMethod,
            options: [(HideMethod.zeroWidth, tr('method_zw')), (HideMethod.variation, tr('method_vs'))],
            onChanged: (v) => setState(() {
              _testMethod = v;
              _testResult = null;
            }),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              NeonButton(label: '① ${tr('test_create')}', onPressed: _createTest),
              NeonButton(label: '③ ${tr('test_check')}', style: NeonButtonStyle.green, onPressed: _checkTest),
            ],
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 18),
            OutputBox(
              glow: _testColor,
              child: Text(_testResult!, style: Neon.mono(size: 14, color: _testColor)),
            ),
          ],
        ],
      ),
    );
  }

  // ----- Toast ---------------------------------------------------------------

  Widget _buildToast() {
    final color = _toastPink ? Neon.pink : Neon.green;
    return Positioned(
      left: 20,
      right: 20,
      bottom: 0,
      child: SafeArea(
        child: IgnorePointer(
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            offset: _toastVisible ? const Offset(0, -0.4) : const Offset(0, 2),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: BoxDecoration(
                  color: Neon.bgCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                  boxShadow: [...Neon.glow(color, strength: 0.6), const BoxShadow(color: Colors.black54, blurRadius: 40)],
                ),
                child: Text(
                  _toastMsg,
                  textAlign: TextAlign.center,
                  style: Neon.display(size: 11, color: color, letterSpacing: 1, weight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades in the encoded output with a slight letter-spacing "snap", like the
/// web version's `reveal` animation (long outputs only fade, for speed).
class _RevealText extends StatelessWidget {
  const _RevealText({super.key, required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final short = text.length < 400;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      builder: (context, t, _) => Opacity(
        opacity: t,
        child: Text(
          text,
          style: style.copyWith(letterSpacing: short ? 8 * (1 - t) : null),
        ),
      ),
    );
  }
}
