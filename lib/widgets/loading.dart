import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'brand.dart';

/// Shows a branded loader overlay only when an operation takes longer than
/// [delay]. Calls made before the delay finishes stay completely invisible.
class AppLoader {
  AppLoader._(this._context, this.label);

  static const Duration delay = Duration(seconds: 3);

  final BuildContext _context;
  final String label;
  Timer? _timer;
  OverlayEntry? _entry;
  bool _done = false;

  static AppLoader start(
    BuildContext context, {
    String label = 'Memuatkan data...',
  }) {
    final loader = AppLoader._(context, label);
    loader._timer = Timer(delay, loader._show);
    return loader;
  }

  void _show() {
    if (_done || !_context.mounted) return;
    _entry = OverlayEntry(builder: (_) => _LoaderOverlay(label: label));
    Overlay.of(_context, rootOverlay: true).insert(_entry!);
  }

  void finish() {
    _done = true;
    _timer?.cancel();
    _entry?.remove();
    _entry = null;
  }

  /// Used by Tetapan to preview the loader behaviour.
  static Future<void> demo(BuildContext context) async {
    final loader = start(context, label: 'Pratonton pemuat MYAMANAH');
    await Future<void>.delayed(const Duration(milliseconds: 4600));
    loader.finish();
  }
}

class _LoaderOverlay extends StatefulWidget {
  const _LoaderOverlay({required this.label});

  final String label;

  @override
  State<_LoaderOverlay> createState() => _LoaderOverlayState();
}

class _LoaderOverlayState extends State<_LoaderOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: AbsorbPointer(
        child: Stack(
          children: [
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: Container(color: AppColors.ink.withValues(alpha: 0.55)),
            ),
            Center(
              child: _FadeInCard(
                child: Container(
                  width: 330,
                  padding: const EdgeInsets.fromLTRB(30, 34, 30, 28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: AppShadows.lifted,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ScaleTransition(
                        scale: Tween<double>(begin: 0.94, end: 1.04).animate(
                          CurvedAnimation(
                            parent: _pulse,
                            curve: Curves.easeInOut,
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/logo_amanah_src.png',
                          height: 68,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Wordmark(size: 19, showMark: false),
                      const SizedBox(height: 6),
                      Text(
                        'Sistem Pengurusan Ahli',
                        style: T.bodySm.copyWith(
                          fontSize: 11.5,
                          color: AppColors.faint,
                        ),
                      ),
                      const SizedBox(height: 26),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: const LinearProgressIndicator(
                          minHeight: 6,
                          backgroundColor: AppColors.line,
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: T.label.copyWith(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FadeInCard extends StatelessWidget {
  const _FadeInCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
