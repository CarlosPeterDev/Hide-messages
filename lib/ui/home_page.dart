import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../audio.dart';
import '../stego/shadow_text.dart';
import 'background.dart';
import 'gauge.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Tab { encode, decode }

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

  _Tab _tab = _Tab.encode;

  // Encode ---------------------------------------------------------------------
  final _visibleCtl = TextEditingController();
  final _hiddenCtl = TextEditingController();
  final _encPassCtl = TextEditingController();
  bool _scatter = false;
  bool _compress = false;
  bool _encoding = false;
  String _lastEncoded = '';
  int _statVisible = 0;
  int _statHidden = 0;
  int _statBytes = 0;
  double _gaugeRatio = 0;
  bool _showCharMap = false;
  // Snapshots used by the char map so it matches the text that was encoded.
  String _mapVisible = '';

  // Decode ---------------------------------------------------------------------
  final _encodedCtl = TextEditingController();
  final _decPassCtl = TextEditingController();
  int _prevEncodedLength = 0;
  bool _decoding = false;
  bool _xray = false;
  String? _decodeVisible;
  _HiddenView _hiddenView = const _HiddenView.placeholder('Hidden message revealed here...');
  bool _decodeStatsVisible = false;
  int _statInvisible = 0;
  String _statStatus = '–';
  Color _statStatusColor = Neon.green;
  int _revealToken = 0;

  // Misc -----------------------------------------------------------------------
  String _toastMsg = '';
  bool _toastVisible = false;
  bool _toastPink = false;
  Timer? _toastTimer;
  bool _sound = true;

  @override
  void initState() {
    super.initState();
    Sfx.instance.init();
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

  void _toggleSound() {
    setState(() {
      _sound = !_sound;
      Sfx.instance.enabled = _sound;
    });
  }

  void _switchTab(_Tab tab) {
    if (tab == _tab) return;
    FocusScope.of(context).unfocus();
    setState(() => _tab = tab);
  }

  int _codePoints(String s) => s.runes.length;

  // ---------------------------------------------------------------------------
  // Encode
  // ---------------------------------------------------------------------------

  Future<void> _encode() async {
    final visible = _visibleCtl.text;
    final hidden = _hiddenCtl.text;
    final password = _encPassCtl.text;

    if (visible.trim().isEmpty && hidden.trim().isEmpty) {
      _toast('⚠ Enter some text first', pink: true);
      return;
    }
    if (hidden.trim().isEmpty) {
      _toast('⚠ Enter a secret message', pink: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _encoding = true);
    try {
      final encoded = await encodeMessage(
        visible: visible,
        hidden: hidden,
        password: password,
        compress: _compress,
        scatter: _scatter,
      );
      if (!mounted) return;

      final hiddenBytes = utf8.encode(hidden).length;
      final visibleBytes = utf8.encode(visible.isEmpty ? ' ' : visible).length;
      setState(() {
        _lastEncoded = encoded;
        _mapVisible = visible;
        _statVisible = _codePoints(visible);
        _statHidden = _codePoints(hidden);
        _statBytes = utf8.encode(encoded).length;
        _gaugeRatio = hiddenBytes / math.max(1, visibleBytes);
        _showCharMap = false;
      });
      Sfx.instance.encode();
      HapticFeedback.mediumImpact();
      _toast(password.isNotEmpty ? '✓ Encoded + AES-256 Encrypted' : '✓ Message encoded successfully');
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
      _toast('⚠ Nothing to copy', pink: true);
      return;
    }
    await Clipboard.setData(ClipboardData(text: _lastEncoded));
    if (mounted) _toast('✓ Copied to clipboard');
  }

  Future<void> _shareEncoded() async {
    if (_lastEncoded.isEmpty) {
      _toast('⚠ Nothing to share', pink: true);
      return;
    }
    try {
      await Share.share(_lastEncoded);
    } catch (e) {
      if (mounted) _toast('⚠ Share failed', pink: true);
    }
  }

  Future<void> _saveEncoded() async {
    if (_lastEncoded.isEmpty) {
      _toast('⚠ Nothing to save', pink: true);
      return;
    }
    final stamp = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:.]'), '-');
    final fileName = 'hidden-message-$stamp.txt';
    final bytes = Uint8List.fromList(utf8.encode(_lastEncoded));
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save encoded message',
        fileName: fileName,
        bytes: bytes,
        type: FileType.custom,
        allowedExtensions: const ['txt'],
      );
      if (!mounted) return;
      if (path != null) _toast('✓ File saved');
    } catch (e) {
      if (mounted) _toast('⚠ Could not save file', pink: true);
    }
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
    if (_xray) _refreshXray();
    if (jumped) {
      Future.delayed(const Duration(milliseconds: 80), () {
        if (mounted && _encodedCtl.text == value) _decode();
      });
    }
  }

  void _refreshXray() => setState(() {});

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) {
      if (mounted) _toast('⚠ Clipboard is empty', pink: true);
      return;
    }
    _encodedCtl.text = text;
    _prevEncodedLength = text.length;
    if (mounted) {
      setState(() {});
      _decode();
    }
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
      _encodedCtl.text = text;
      _prevEncodedLength = text.length;
      if (mounted) {
        setState(() {});
        _decode();
      }
    } catch (e) {
      if (mounted) _toast('⚠ Could not read file', pink: true);
    }
  }

  Future<void> _decode() async {
    final input = _encodedCtl.text;
    final password = _decPassCtl.text;
    if (input.isEmpty) {
      _toast('⚠ Paste some text to decode', pink: true);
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

      if (result.error == DecodeError.passwordRequired) {
        setState(() {
          _hiddenView = const _HiddenView('🔒 This message is AES encrypted — enter the password above and decode again',
              color: Neon.yellow);
          _statStatus = 'LOCKED';
          _statStatusColor = Neon.yellow;
        });
      } else if (result.error == DecodeError.wrongPassword) {
        setState(() {
          _hiddenView = const _HiddenView('⚠ Wrong password — decryption failed', color: Neon.pink);
          _statStatus = 'WRONG KEY';
          _statStatusColor = Neon.pink;
        });
        HapticFeedback.heavyImpact();
      } else if (result.error != null) {
        setState(() {
          _hiddenView = const _HiddenView('⚠ Could not decode this message', color: Neon.pink);
          _statStatus = 'ERROR';
          _statStatusColor = Neon.pink;
        });
      } else if (result.hidden != null && result.hidden!.isNotEmpty) {
        await _matrixReveal(result.hidden!, token);
        if (!mounted || token != _revealToken) return;
        var status = 'FOUND';
        if (result.isEncrypted) status += ' · 🔓 AES';
        if (result.isCompressed) status += ' · 📦 LZ';
        setState(() {
          _statStatus = status;
          _statStatusColor = Neon.green;
        });
        Sfx.instance.decodeSuccess();
        HapticFeedback.lightImpact();
        _toast('✓ Hidden message revealed!');
      } else if (result.count > 0) {
        setState(() {
          _hiddenView = const _HiddenView('⚠ Invisible characters found but they could not be decoded (different encoder?)',
              color: Neon.pink);
          _statStatus = 'PARTIAL';
          _statStatusColor = Neon.pink;
        });
      } else {
        setState(() {
          _hiddenView = const _HiddenView.placeholder('No hidden message found');
          _statStatus = 'CLEAN';
          _statStatusColor = Neon.cyan;
        });
      }
    } catch (e) {
      if (mounted) _toast('⚠ Decode error: $e', pink: true);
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
      _hiddenView = const _HiddenView.placeholder('Hidden message revealed here...');
      _decodeStatsVisible = false;
      _xray = false;
    });
  }

  Future<void> _copyRevealed() async {
    if (!_hiddenView.revealed) return;
    await Clipboard.setData(ClipboardData(text: _hiddenView.text));
    if (mounted) _toast('✓ Secret copied');
  }

  void _toggleXray() {
    if (_xray) {
      setState(() => _xray = false);
      return;
    }
    if (_encodedCtl.text.isEmpty) {
      _toast('⚠ No text to X-Ray', pink: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _xray = true);
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Neon.bgDark,
      body: Stack(
        children: [
          const Positioned.fill(child: CyberBackground()),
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
                        child: _tab == _Tab.encode
                            ? KeyedSubtree(key: const ValueKey('encode'), child: _buildEncodeCard())
                            : KeyedSubtree(key: const ValueKey('decode'), child: _buildDecodeCard()),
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
                Text(
                  '◈ ZERO-WIDTH UNICODE STEGANOGRAPHY ◈',
                  textAlign: TextAlign.center,
                  style: Neon.mono(size: 10, color: Neon.textDim, letterSpacing: 4),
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
                  'CONCEAL MESSAGES WITHIN THE INVISIBLE',
                  textAlign: TextAlign.center,
                  style: Neon.mono(size: 11, color: Neon.textDim, letterSpacing: 2.5),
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
                          'UTF-8 · AES-256 · LZSTRING · SCATTER',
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
        Positioned(
          top: 0,
          right: 0,
          child: GestureDetector(
            onTap: _toggleSound,
            child: Opacity(
              opacity: _sound ? 1 : 0.4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: Neon.cyan.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Neon.borderDim),
                ),
                child: Icon(_sound ? Icons.volume_up_rounded : Icons.volume_off_rounded, size: 18, color: Neon.cyan),
              ),
            ),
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
                  size: 13,
                  color: active ? Neon.cyan : Neon.textDim,
                  letterSpacing: 3,
                  shadows: active ? Neon.textGlow(Neon.cyan) : null,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      );
    }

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
              alignment: _tab == _Tab.encode ? Alignment.centerLeft : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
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
          Row(children: [button(_Tab.encode, '⬡ ENCODE'), button(_Tab.decode, '⬡ DECODE')]),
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
          const SectionLabel('Visible Text'),
          NeonTextField(
            controller: _visibleCtl,
            hint: 'Enter the text that everyone will see...',
            onChanged: (_) => Sfx.instance.tick(),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Secret Message'),
          NeonTextField(
            controller: _hiddenCtl,
            hint: 'Enter your secret hidden message... (supports emoji 🌟, Arabic العربية, Chinese 中文)',
            onChanged: (_) => Sfx.instance.tick(),
          ),
          const SizedBox(height: 22),
          _buildOptions(),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              NeonButton(label: '⬡ Encode Message', busy: _encoding, onPressed: _encode),
              NeonButton(label: '✕ Clear', style: NeonButtonStyle.pink, onPressed: _clearEncode),
            ],
          ),
          const SizedBox(height: 28),
          const SectionLabel('Encoded Output'),
          OutputBox(
            glow: _lastEncoded.isEmpty ? null : Neon.cyan,
            child: _lastEncoded.isEmpty
                ? const Placeholder0('Your steganographic text will appear here...')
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
                StatItem(label: 'Visible:', value: '$_statVisible'),
                StatItem(label: 'Hidden chars:', value: '$_statHidden', color: Neon.pink),
                StatItem(label: 'Output bytes:', value: '$_statBytes', color: Neon.purple),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                NeonButton(label: '⬡ Copy', small: true, style: NeonButtonStyle.green, onPressed: _copyEncoded),
                NeonButton(label: '⤴ Share', small: true, onPressed: _shareEncoded),
                NeonButton(label: '⬇ Save .txt', small: true, onPressed: _saveEncoded),
                NeonButton(
                  label: _showCharMap ? '⬡ Hide Map' : '⬡ Char Map',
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
              NeonToggle(label: 'Scatter Mode', caption: 'Scatter', value: _scatter, onChanged: (v) => setState(() => _scatter = v)),
              NeonToggle(label: 'LZString', caption: 'Compress', value: _compress, onChanged: (v) => setState(() => _compress = v)),
            ],
          ),
          const SizedBox(height: 18),
          Text('AES-256 PASSWORD (OPTIONAL)', style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
          const SizedBox(height: 6),
          NeonTextField(
            controller: _encPassCtl,
            hint: 'Leave empty for no encryption...',
            obscure: true,
            onChanged: (_) => Sfx.instance.tick(),
          ),
        ],
      ),
    );
  }

  Widget _buildCharMap() {
    final visibleChars = _mapVisible.runes.take(14).toList();
    String hex(int cp) => cp.toRadixString(16).toUpperCase().padLeft(4, '0');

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
          for (final (sym, name, code) in const [
            ('★', 'MARKER', 'FEFF'),
            ('0', '0 BIT', '200B'),
            ('1', '1 BIT', '200C'),
            ('|', 'DELIM', '200D'),
          ])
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
            'Paste Encoded Text',
            trailing: Text('AUTO-DECODES ON PASTE', style: Neon.mono(size: 8, color: Neon.green)),
          ),
          NeonTextField(
            controller: _encodedCtl,
            hint: 'Paste text here — decoding starts automatically...',
            minLines: 5,
            onChanged: _onEncodedChanged,
          ),
          const SizedBox(height: 22),
          const SectionLabel('Password (if AES encrypted)'),
          NeonTextField(
            controller: _decPassCtl,
            hint: 'Enter password if message is encrypted...',
            obscure: true,
            onChanged: (_) => Sfx.instance.tick(),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              NeonButton(label: '⬡ Decode Message', busy: _decoding, onPressed: _decode),
              NeonButton(label: '⎘ Paste', small: true, style: NeonButtonStyle.green, onPressed: _pasteFromClipboard),
              NeonButton(label: '⬆ Import .txt', small: true, onPressed: _importFile),
              NeonButton(label: _xray ? '⬡ Close X-Ray' : '⬡ X-Ray', small: true, style: NeonButtonStyle.yellow, onPressed: _toggleXray),
              NeonButton(label: '✕ Clear', small: true, style: NeonButtonStyle.pink, onPressed: _clearDecode),
            ],
          ),
          if (_xray) _buildXray(xrayText),
          const SizedBox(height: 24),
          const SectionLabel('Visible Text'),
          OutputBox(
            glow: Neon.cyan,
            child: (_decodeVisible == null)
                ? const Placeholder0('Visible text extracted here...')
                : _decodeVisible!.isEmpty
                    ? const Placeholder0('No visible text found')
                    : SelectableText(_decodeVisible!, style: Neon.mono(size: 14, height: 1.7)),
          ),
          const SizedBox(height: 18),
          const SectionLabel('Extracted Secret Message'),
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
              alignment: Alignment.centerLeft,
              child: NeonButton(label: '⬡ Copy secret', small: true, style: NeonButtonStyle.green, onPressed: _copyRevealed),
            ),
          ],
          if (_decodeStatsVisible) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                StatItem(label: 'Invisible chars:', value: '$_statInvisible'),
                StatItem(label: 'Status:', value: _statStatus, color: _statStatusColor),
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
      if (runKind == null) return;
      final s = run.toString();
      run.clear();
      switch (runKind) {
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
          add('vis', String.fromCharCode(rune));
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
                  style: Neon.display(size: 11, color: color, letterSpacing: 1.5, weight: FontWeight.w600),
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
