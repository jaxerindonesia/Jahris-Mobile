import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Nada visual dialog: menentukan warna ikon dan tombol utama.
enum AppDialogTone { primary, danger, success, warning }

/// Dialog standar JAHRIS: kartu navy berbingkai tipis, ikon bulat di atas,
/// judul + pesan rata tengah, dan dua tombol sama lebar.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    this.message,
    this.icon,
    this.tone = AppDialogTone.primary,
    this.content,
    this.actions,
    this.confirmLabel = 'Ya',
    this.cancelLabel = 'Batal',
    this.onConfirm,
    this.onCancel,
  });

  final String title;
  final String? message;
  final IconData? icon;
  final AppDialogTone tone;

  /// Isi tambahan (mis. TextField atau daftar pilihan) di bawah pesan.
  final Widget? content;

  /// Mengganti dua tombol bawaan. Isi `null` memakai tombol Batal + konfirmasi.
  final List<Widget>? actions;

  final String confirmLabel;
  final String? cancelLabel;

  /// Bawaan: `Navigator.pop(true)`.
  final VoidCallback? onConfirm;

  /// Bawaan: `Navigator.pop(false)`.
  final VoidCallback? onCancel;

  static Color toneColor(AppDialogTone tone) => switch (tone) {
    AppDialogTone.primary => AppColors.primary,
    AppDialogTone.danger => AppColors.danger,
    AppDialogTone.success => AppColors.success,
    AppDialogTone.warning => AppColors.warning,
  };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final muted = dark ? AppColors.darkMuted : AppColors.lightMuted;
    final border = dark ? AppColors.darkBorder : AppColors.lightBorder;
    final color = toneColor(tone);
    final buttons =
        actions ??
        [
          if (cancelLabel case final cancel?)
            AppDialogButton.secondary(
              label: cancel,
              onPressed: onCancel ?? () => Navigator.of(context).pop(false),
            ),
          AppDialogButton.primary(
            label: confirmLabel,
            tone: tone,
            onPressed: onConfirm ?? () => Navigator.of(context).pop(true),
          ),
        ];

    return Dialog(
      backgroundColor: dark ? AppColors.darkDialog : AppColors.lightSurface,
      surfaceTintColor: AppColors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: border),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (icon case final iconData?) ...[
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.14),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Icon(iconData, color: color, size: 28),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: text,
                fontSize: AppFontSize.heading,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (message case final msg?) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: AppFontSize.body,
                  height: 1.4,
                ),
              ),
            ],
            if (content case final body?) ...[
              const SizedBox(height: AppSpacing.md),
              body,
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              spacing: AppSpacing.sm,
              children: [for (final b in buttons) Expanded(child: b)],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tombol dialog setinggi 46 dengan sudut seragam.
class AppDialogButton extends StatelessWidget {
  const AppDialogButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = AppDialogTone.primary,
  }) : _filled = true;

  const AppDialogButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
  }) : tone = AppDialogTone.primary,
       _filled = false;

  final String label;
  final VoidCallback? onPressed;
  final AppDialogTone tone;
  final bool _filled;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.medium),
    );
    final child = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return SizedBox(
      height: 46,
      child: _filled
          ? FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppDialog.toneColor(tone),
                foregroundColor: AppColors.onPrimary,
                elevation: 0,
                shape: shape,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              child: child,
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: dark
                    ? AppColors.darkText
                    : AppColors.lightText,
                side: BorderSide(
                  color: dark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                shape: shape,
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
              child: child,
            ),
    );
  }
}

/// Opsi pilihan untuk [showAppChoiceDialog].
class AppDialogOption<T> {
  const AppDialogOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

Future<T?> _show<T>(BuildContext context, Widget dialog) => showDialog<T>(
  context: context,
  barrierColor: AppColors.darkBackground.withValues(alpha: 0.7),
  builder: (_) => dialog,
);

/// Dialog konfirmasi standar. Mengembalikan `true` jika dikonfirmasi.
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  IconData? icon,
  AppDialogTone tone = AppDialogTone.primary,
  String confirmLabel = 'Ya',
  String? cancelLabel = 'Batal',
}) async {
  final result = await _show<bool>(
    context,
    AppDialog(
      title: title,
      message: message,
      icon: icon,
      tone: tone,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
  return result ?? false;
}

/// Dialog dengan isi bebas (mis. form). Pakai [AppDialog] sebagai `dialog`.
Future<T?> showAppDialog<T>(BuildContext context, Widget dialog) =>
    _show<T>(context, dialog);

/// Dialog pilihan satu dari beberapa opsi.
Future<T?> showAppChoiceDialog<T>(
  BuildContext context, {
  required String title,
  String? message,
  IconData? icon,
  required List<AppDialogOption<T>> options,
}) => _show<T>(
  context,
  Builder(
    builder: (context) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      final border = dark ? AppColors.darkBorder : AppColors.lightBorder;
      final text = dark ? AppColors.darkText : AppColors.lightText;
      return AppDialog(
        title: title,
        message: message,
        icon: icon,
        content: Column(
          spacing: AppSpacing.sm,
          children: [
            for (final option in options)
              Material(
                color: AppColors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                  onTap: () => Navigator.of(context).pop(option.value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.compact,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      spacing: AppSpacing.compact,
                      children: [
                        if (option.icon case final i?)
                          Icon(i, size: 20, color: AppColors.primary),
                        Expanded(
                          child: Text(
                            option.label,
                            style: TextStyle(
                              color: text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: border),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          AppDialogButton.secondary(
            label: 'Batal',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    },
  ),
);
