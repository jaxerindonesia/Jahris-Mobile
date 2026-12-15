import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

enum AppSnackType { success, error, info }

OverlayEntry? _activeEntry;

/// Notifikasi JAHRIS: kartu yang turun dari atas layar dengan animasi
/// pantul, ikon "pop", dan garis hitung mundur. Ketuk atau geser ke atas
/// untuk menutup. Hanya satu notifikasi tampil sekaligus.
void showAppSnackBar(
  BuildContext context,
  String message, {
  AppSnackType type = AppSnackType.info,
  Duration? duration,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    // Konteks di atas Navigator (tanpa Overlay): pakai snackbar biasa.
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    return;
  }

  _removeActive();
  switch (type) {
    case AppSnackType.success:
      unawaited(HapticFeedback.mediumImpact());
    case AppSnackType.error:
      unawaited(HapticFeedback.heavyImpact());
    case AppSnackType.info:
      unawaited(HapticFeedback.selectionClick());
  }

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopToast(
      message: message,
      type: type,
      duration:
          duration ??
          (type == AppSnackType.error
              ? const Duration(seconds: 4)
              : const Duration(milliseconds: 3200)),
      onDismissed: () {
        if (identical(_activeEntry, entry)) _activeEntry = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _activeEntry = entry;
  overlay.insert(entry);
}

void _removeActive() {
  final entry = _activeEntry;
  _activeEntry = null;
  if (entry != null && entry.mounted) entry.remove();
}

class _TopToast extends StatefulWidget {
  const _TopToast({
    required this.message,
    required this.type,
    required this.duration,
    required this.onDismissed,
  });

  final String message;
  final AppSnackType type;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_TopToast> createState() => _TopToastState();
}

class _TopToastState extends State<_TopToast> with TickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  late final Animation<Offset> _slide =
      Tween(begin: const Offset(0, -1.4), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _entrance,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        ),
      );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _entrance,
    curve: const Interval(0, 0.4, curve: Curves.easeOut),
  );
  late final Animation<double> _iconScale = CurvedAnimation(
    parent: _entrance,
    curve: const Interval(0.35, 1, curve: Curves.elasticOut),
  );

  double _dragOffset = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _entrance.forward();
    _countdown.forward().whenComplete(() {
      if (mounted && _countdown.isCompleted) _close();
    });
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _countdown.stop();
    await _entrance.reverse();
    widget.onDismissed();
  }

  @override
  void dispose() {
    _entrance.dispose();
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (icon, base, title) = switch (widget.type) {
      AppSnackType.success => (
        Icons.check_circle_rounded,
        AppColors.success,
        'Berhasil',
      ),
      AppSnackType.error => (Icons.error_rounded, AppColors.danger, 'Gagal'),
      AppSnackType.info => (Icons.info_rounded, AppColors.info, 'Informasi'),
    };
    final color = base.readable(context);
    final surface = isDark
        ? AppColors.darkSurfaceRaised
        : AppColors.lightSurface;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    return Positioned(
      top: MediaQuery.paddingOf(context).top + AppSpacing.sm,
      left: AppSpacing.md,
      right: AppSpacing.md,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Transform.translate(
            offset: Offset(0, _dragOffset.clamp(-200, 0)),
            child: GestureDetector(
              onTap: _close,
              onVerticalDragUpdate: (details) =>
                  setState(() => _dragOffset += details.delta.dy),
              onVerticalDragEnd: (details) {
                if (_dragOffset < -24 ||
                    (details.primaryVelocity ?? 0) < -300) {
                  _close();
                } else {
                  setState(() => _dragOffset = 0);
                }
              },
              child: Semantics(
                liveRegion: true,
                label: '$title. ${widget.message}',
                child: Material(
                  color: AppColors.transparent,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: color.withValues(alpha: 0.45)),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: isDark ? 0.30 : 0.22),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.md,
                            AppSpacing.compact,
                            AppSpacing.md,
                          ),
                          child: Row(
                            children: [
                              ScaleTransition(
                                scale: _iconScale,
                                child: Container(
                                  width: AppSizes.avatar,
                                  height: AppSizes.avatar,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.18),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    icon,
                                    color: color,
                                    size: AppSizes.iconLarge - 4,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.compact),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(
                                        color: color,
                                        fontWeight: FontWeight.w700,
                                        fontSize: AppFontSize.title,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.message,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: AppFontSize.body,
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: _close,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: mutedColor,
                                  size: AppSizes.iconSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _countdown,
                          builder: (_, _) => Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: 1 - _countdown.value,
                              child: Container(height: 3, color: color),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
