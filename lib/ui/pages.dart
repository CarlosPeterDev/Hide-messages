import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../store.dart';
import 'background.dart';
import 'theme.dart';
import 'widgets.dart';

/// Shared frame for the secondary pages (settings, history).
class NeonPage extends StatelessWidget {
  const NeonPage({super.key, required this.title, required this.child, this.actions = const []});

  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.i,
      builder: (context, _) => Scaffold(
        backgroundColor: Neon.bgDark,
        body: Stack(
          children: [
            Positioned.fill(child: CyberBackground(animate: AppStore.i.background)),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Neon.cyan),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(
                          child: Text(title.toUpperCase(), style: Neon.display(size: 14, letterSpacing: 4, shadows: Neon.textGlow(Neon.cyan))),
                        ),
                        ...actions,
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                      child: Center(
                        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 700), child: child),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of mutually exclusive choices.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, label) in options)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(v);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Neon.cyan.withValues(alpha: v == value ? 0.16 : 0.04),
                border: Border.all(color: v == value ? Neon.cyan.withValues(alpha: 0.7) : Neon.borderDim),
                boxShadow: v == value ? [BoxShadow(color: Neon.cyan.withValues(alpha: 0.2), blurRadius: 10)] : null,
              ),
              child: Text(label, style: Neon.mono(size: 12, color: v == value ? Neon.cyan : Neon.textDim)),
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Settings
// -----------------------------------------------------------------------------

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.i,
      builder: (context, _) {
        final s = AppStore.i;
        return NeonPage(
          title: tr('settings_title'),
          child: NeonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel(tr('language')),
                ChoiceRow<String>(
                  value: s.language,
                  options: [('system', tr('lang_system')), ('en', 'English'), ('ar', 'العربية')],
                  onChanged: (v) => s.update(language: v),
                ),
                const SizedBox(height: 24),
                SectionLabel(tr('theme')),
                ChoiceRow<bool>(
                  value: s.light,
                  options: [(false, tr('theme_dark')), (true, tr('theme_light'))],
                  onChanged: (v) => s.update(light: v),
                ),
                const SizedBox(height: 24),
                NeonToggle(label: tr('set_sound'), caption: '', value: s.sound, onChanged: (v) => s.update(sound: v)),
                const SizedBox(height: 14),
                NeonToggle(label: tr('set_matrix'), caption: '', value: s.matrix, onChanged: (v) => s.update(matrix: v)),
                const SizedBox(height: 14),
                NeonToggle(label: tr('set_bg'), caption: '', value: s.background, onChanged: (v) => s.update(background: v)),
                const SizedBox(height: 14),
                NeonToggle(label: tr('set_history'), caption: '', value: s.saveHistory, onChanged: (v) => s.update(saveHistory: v)),
                const SizedBox(height: 28),
                SectionLabel(tr('about')),
                Text(tr('about_text', {'v': appVersion}), style: Neon.mono(size: 12, color: Neon.textDim)),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// History
// -----------------------------------------------------------------------------

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String? _open;

  String _fmt(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}  ${two(t.hour)}:${two(t.minute)}';
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Neon.bgCard,
        content: Text(tr('clear_confirm'), style: Neon.mono(size: 14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'), style: Neon.mono(color: Neon.textDim))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('delete'), style: Neon.mono(color: Neon.pink))),
        ],
      ),
    );
    if (ok == true) AppStore.i.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: AppStore.i, builder: (context, _) => _buildPage());
  }

  Widget _buildPage() {
    final list = AppStore.i.history;
    return NeonPage(
      title: tr('history_title'),
      actions: [
        if (list.isNotEmpty)
          IconButton(icon: const Icon(Icons.delete_sweep_rounded, color: Neon.pink), tooltip: tr('clear_all'), onPressed: _confirmClear),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('history_note'), style: Neon.mono(size: 11, color: Neon.textDim)),
          const SizedBox(height: 14),
          if (list.isEmpty)
            OutputBox(child: Placeholder0(tr('history_empty')))
          else
            for (final e in list) _entry(e),
        ],
      ),
    );
  }

  Widget _entry(HistoryEntry e) {
    final open = _open == e.id;
    final accent = e.wasEncode ? Neon.cyan : Neon.green;
    final preview = (e.visible.isNotEmpty ? e.visible : e.encodedText).replaceAll('\n', ' ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Neon.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: open ? accent.withValues(alpha: 0.5) : Neon.borderDim),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _open = open ? null : e.id),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Chip0(color: accent, child: Text(tr(e.wasEncode ? 'kind_encoded' : 'kind_decoded'), style: Neon.mono(size: 10, color: accent))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: Neon.mono(size: 13)),
                        Text(
                          '${_fmt(e.time)}${e.aes ? '  🔓 AES' : ''}${e.compress ? '  📦 LZ' : ''}',
                          style: Neon.mono(size: 10, color: Neon.textDim),
                        ),
                      ],
                    ),
                  ),
                  Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Neon.textDim),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (e.visible.isNotEmpty) ...[
                    Text(tr('cover_label').toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
                    const SizedBox(height: 4),
                    SelectableText(e.visible, style: Neon.mono(size: 13)),
                    const SizedBox(height: 10),
                  ],
                  Text(tr('secret_label').toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
                  const SizedBox(height: 4),
                  if (e.secret != null)
                    SelectableText(e.secret!, style: Neon.mono(size: 13, color: Neon.green))
                  else
                    Text(tr('secret_not_stored'), style: Neon.mono(size: 12, color: Neon.yellow)),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      NeonButton(
                        label: tr('open_decode'),
                        small: true,
                        onPressed: () => Navigator.of(context).pop(e),
                      ),
                      NeonButton(
                        label: tr('copy_encoded'),
                        small: true,
                        style: NeonButtonStyle.green,
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: e.encodedText));
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(tr('t_copied'), style: Neon.mono(size: 12, color: Neon.green)), backgroundColor: Neon.bgCard),
                          );
                        },
                      ),
                      NeonButton(
                        label: tr('delete'),
                        small: true,
                        style: NeonButtonStyle.pink,
                        onPressed: () => AppStore.i.removeHistory(e.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
