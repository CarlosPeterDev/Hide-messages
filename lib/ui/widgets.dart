import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import 'theme.dart';

// -----------------------------------------------------------------------------
// Text helpers
// -----------------------------------------------------------------------------

class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style, required this.colors});

  final String text;
  final TextStyle style;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(colors: colors).createShader(bounds),
      child: Text(text, style: style.copyWith(color: Colors.white), textAlign: TextAlign.center),
    );
  }
}

/// Small uppercase label with a fading rule, used above every field.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Flexible(
            child: Text(
              text.toUpperCase(),
              style: Neon.display(size: 9, weight: FontWeight.w400, color: Neon.textDim, letterSpacing: 4),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Neon.borderDim, Colors.transparent]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Containers
// -----------------------------------------------------------------------------

class NeonCard extends StatelessWidget {
  const NeonCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Neon.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Neon.borderDim),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(padding: const EdgeInsets.all(22), child: child),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Colors.transparent, Neon.cyan, Colors.transparent]),
                boxShadow: [BoxShadow(color: Neon.cyan.withValues(alpha: 0.6), blurRadius: 10)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OutputBox extends StatelessWidget {
  const OutputBox({super.key, required this.child, this.glow});

  final Widget child;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 80),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: glow != null ? glow!.withValues(alpha: 0.4) : Neon.borderDim),
        boxShadow: glow != null ? [BoxShadow(color: glow!.withValues(alpha: 0.10), blurRadius: 20)] : null,
      ),
      child: child,
    );
  }
}

class Placeholder0 extends StatelessWidget {
  const Placeholder0(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Neon.mono(color: Neon.cyan.withValues(alpha: 0.25)).copyWith(fontStyle: FontStyle.italic),
      );
}

// -----------------------------------------------------------------------------
// Inputs
// -----------------------------------------------------------------------------

class NeonTextField extends StatelessWidget {
  const NeonTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.minLines = 4,
    this.maxLines = 10,
    this.obscure = false,
    this.onChanged,
    this.focusNode,
    this.private = false,
    this.suffix,
    this.singleLine = false,
  });

  final TextEditingController controller;
  final String hint;
  final int minLines;
  final int maxLines;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;

  /// Turns off keyboard suggestions, autocorrect and personalised learning so
  /// the keyboard never learns or stores what is typed.
  final bool private;
  final Widget? suffix;
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c, width: w),
        );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      obscureText: obscure,
      minLines: (obscure || singleLine) ? 1 : minLines,
      maxLines: (obscure || singleLine) ? 1 : maxLines,
      keyboardType: (obscure || singleLine) ? TextInputType.visiblePassword : TextInputType.multiline,
      enableSuggestions: !(private || obscure),
      autocorrect: !(private || obscure),
      enableIMEPersonalizedLearning: !(private || obscure),
      style: Neon.mono(size: 14),
      cursorColor: Neon.cyan,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: Neon.mono(color: Neon.cyan.withValues(alpha: 0.22)),
        hintMaxLines: 3,
        filled: true,
        fillColor: Neon.cyan.withValues(alpha: 0.03),
        suffixIcon: suffix,
        contentPadding: EdgeInsets.all((obscure || singleLine) ? 14 : 16),
        enabledBorder: border(Neon.borderDim),
        focusedBorder: border(Neon.cyan.withValues(alpha: 0.5), 1.4),
        border: border(Neon.borderDim),
      ),
    );
  }
}

class NeonToggle extends StatelessWidget {
  const NeonToggle({super.key, required this.label, required this.caption, required this.value, required this.onChanged});

  final String label;
  final String caption;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(caption.toUpperCase(), style: Neon.display(size: 8, weight: FontWeight.w400, color: Neon.textDim)),
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(!value);
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 44,
                height: 24,
                decoration: BoxDecoration(
                  color: Neon.cyan.withValues(alpha: value ? 0.15 : 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: value ? Neon.cyan.withValues(alpha: 0.5) : Neon.borderDim),
                  boxShadow: value ? [BoxShadow(color: Neon.cyan.withValues(alpha: 0.2), blurRadius: 10)] : null,
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value ? Neon.cyan : Neon.textDim,
                      boxShadow: value ? [const BoxShadow(color: Neon.cyan, blurRadius: 8)] : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(label, style: Neon.mono(size: 12)),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Buttons
// -----------------------------------------------------------------------------

enum NeonButtonStyle { primary, pink, green, yellow }

class NeonButton extends StatefulWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = NeonButtonStyle.primary,
    this.small = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final NeonButtonStyle style;
  final bool small;
  final bool busy;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _down = false;

  (Color, Color, Color) get _colors {
    switch (widget.style) {
      case NeonButtonStyle.primary:
        return (Neon.cyan, Neon.cyan, Neon.pink);
      case NeonButtonStyle.pink:
        return (Neon.pink, Neon.pink, Neon.purple);
      case NeonButtonStyle.green:
        return (Neon.green, Neon.green, Neon.cyan);
      case NeonButtonStyle.yellow:
        return (Neon.yellow, Neon.yellow, Neon.cyan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (fg, a, b) = _colors;
    final enabled = widget.onPressed != null && !widget.busy;
    final pad = widget.small
        ? const EdgeInsets.symmetric(horizontal: 16, vertical: 11)
        : const EdgeInsets.symmetric(horizontal: 26, vertical: 16);

    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: pad,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: LinearGradient(
                colors: [a.withValues(alpha: _down ? 0.28 : 0.15), b.withValues(alpha: _down ? 0.28 : 0.15)],
              ),
              border: Border.all(color: fg.withValues(alpha: _down ? 1 : 0.4)),
              boxShadow: _down ? Neon.glow(fg, strength: 0.7) : [BoxShadow(color: fg.withValues(alpha: 0.15), blurRadius: 20)],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.busy) ...[
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    widget.label.toUpperCase(),
                    style: Neon.display(size: widget.small ? 10 : 11, color: fg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Small pieces
// -----------------------------------------------------------------------------

class BlinkingDot extends StatefulWidget {
  const BlinkingDot({super.key, this.color = Neon.cyan, this.size = 6});

  final Color color;
  final double size;

  @override
  State<BlinkingDot> createState() => _BlinkingDotState();
}

class _BlinkingDotState extends State<BlinkingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.3).animate(_c),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color,
          boxShadow: Neon.glow(widget.color, strength: 0.8),
        ),
      ),
    );
  }
}

class StatItem extends StatelessWidget {
  const StatItem({super.key, required this.label, required this.value, this.color = Neon.cyan});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color, boxShadow: Neon.glow(color, strength: 0.6)),
        ),
        const SizedBox(width: 8),
        Text('$label ', style: Neon.mono(size: 11, color: Neon.textDim)),
        Flexible(
          child: Text(
            value,
            style: Neon.display(size: 13, color: color, letterSpacing: 0.5, shadows: [Shadow(color: color, blurRadius: 10)]),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class Chip0 extends StatelessWidget {
  const Chip0({super.key, required this.child, required this.color});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: child,
    );
  }
}


// -----------------------------------------------------------------------------
// Password field: show/hide, optional generator and a strength meter
// -----------------------------------------------------------------------------

/// Rough 0..4 strength score (length and character variety).
int passwordStrength(String pw) {
  if (pw.isEmpty) return 0;
  var score = 0;
  if (pw.length >= 8) score++;
  if (pw.length >= 12) score++;
  final classes = [
    RegExp(r'[a-z]'),
    RegExp(r'[A-Z]'),
    RegExp(r'[0-9]'),
    RegExp(r'[^A-Za-z0-9]'),
  ].where((r) => r.hasMatch(pw)).length;
  if (classes >= 3) score++;
  if (pw.length >= 16 && classes >= 3) score++;
  return score.clamp(1, 4);
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.showMeter = false,
    this.onGenerate,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final bool showMeter;

  /// When set, a "Generate" button is shown; it should fill the controller.
  final VoidCallback? onGenerate;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  /// Lets a parent reveal the field after generating a password.
  void reveal() => setState(() => _visible = true);

  @override
  Widget build(BuildContext context) {
    final pw = widget.controller.text;
    final strength = passwordStrength(pw);
    final labels = [tr('pw_weak'), tr('pw_weak'), tr('pw_fair'), tr('pw_good'), tr('pw_strong')];
    final colors = [Neon.pink, Neon.pink, Neon.yellow, Neon.cyan, Neon.green];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeonTextField(
          controller: widget.controller,
          hint: widget.hint,
          obscure: !_visible,
          private: true,
          singleLine: true,
          onChanged: (v) {
            widget.onChanged?.call(v);
            setState(() {});
          },
          suffix: IconButton(
            icon: Icon(_visible ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20, color: Neon.textDim),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
        if (widget.showMeter || widget.onGenerate != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              if (widget.showMeter && pw.isNotEmpty) ...[
                for (var i = 1; i <= 4; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsetsDirectional.only(end: 4),
                      decoration: BoxDecoration(
                        color: i <= strength ? colors[strength] : Neon.cyan.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Text(labels[strength], style: Neon.mono(size: 11, color: colors[strength])),
              ] else
                const Spacer(),
              if (widget.onGenerate != null) ...[
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () {
                    widget.onGenerate!();
                    reveal();
                  },
                  child: Text('⚄ ${tr('generate')}', style: Neon.mono(size: 12, color: Neon.green)),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
