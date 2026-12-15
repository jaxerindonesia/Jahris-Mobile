import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/overtime_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/list_states.dart';
import '../face/model.dart';
import 'model.dart';
import 'provider.dart';

class OvertimeView extends ConsumerWidget {
  const OvertimeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(overtimeProvider);
    final palette = _OvertimePalette.of(context);
    return Scaffold(
      backgroundColor: palette.scaffold,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.background),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Row(
                  children: [
                    Tooltip(
                      message: 'Kembali',
                      child: Material(
                        color: palette.headerButton,
                        shape: CircleBorder(
                          side: BorderSide(color: palette.headerButtonBorder),
                        ),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(context).maybePop(),
                          child: SizedBox.square(
                            dimension: 36,
                            child: Icon(
                              Icons.chevron_left_rounded,
                              color: palette.text,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Lembur',
                        textAlign: TextAlign.center,
                        style: OvertimeTheme.title.copyWith(
                          color: palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 36),
                  ],
                ),
              ),
              Expanded(
                child: value.when(
                  loading: () => const ListLoading(),
                  error: (error, _) => ListError(
                    message: networkErrorMessage(
                      error,
                      fallback: 'Data lembur gagal dimuat.',
                    ),
                    onRetry: () => ref.invalidate(overtimeProvider),
                  ),
                  data: (data) => _Content(data: data),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: OvertimeTheme.primary,
                      foregroundColor: OvertimeTheme.white,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => _showRequestForm(context),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Ajukan Lembur',
                      style: OvertimeTheme.button,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRequestForm(BuildContext context) {
    final palette = _OvertimePalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: palette.tile,
      builder: (_) => const _RequestForm(),
    );
  }
}

/// Menampilkan hasil aksi lembur sebagai snackbar bergaya JAHRIS.
void _notify(BuildContext context, OvertimeActionResult result) {
  if (!context.mounted) return;
  showAppSnackBar(
    context,
    result.message,
    type: result.ok ? AppSnackType.success : AppSnackType.error,
  );
}

Future<FaceVerifyResult?> _verifyFace(
  BuildContext context,
  FaceFlowArgs args,
) => context.push<FaceVerifyResult>('/face/verify', extra: args);

class _RequestForm extends ConsumerStatefulWidget {
  const _RequestForm();

  @override
  ConsumerState<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends ConsumerState<_RequestForm> {
  final _description = TextEditingController();
  DateTime _date = DateTime.now();
  bool _submitting = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final result = await ref
        .read(overtimeProvider.notifier)
        .request(date: _date, description: _description.text);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (result.ok) Navigator.of(context).pop();
    _notify(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final palette = _OvertimePalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Ajukan Lembur',
            style: OvertimeTheme.title.copyWith(color: palette.text),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Setelah diajukan, lakukan check in lembur pada tanggal tersebut.',
            style: OvertimeTheme.tileNote.copyWith(color: palette.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          _FieldLabel('TANGGAL LEMBUR', color: palette.muted),
          const SizedBox(height: AppSpacing.xs),
          Material(
            color: palette.tile,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(color: palette.tileBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _submitting ? null : _pickDate,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.compact),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: OvertimeTheme.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(AppRadius.medium),
                      ),
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        color: OvertimeTheme.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.compact),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat('EEEE', 'id_ID').format(_date),
                            style: OvertimeTheme.tileNote.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('d MMMM yyyy', 'id_ID').format(_date),
                            style: OvertimeTheme.button.copyWith(
                              color: palette.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Ubah',
                      style: OvertimeTheme.tileNote.copyWith(
                        color: OvertimeTheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: OvertimeTheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _FieldLabel('KETERANGAN PEKERJAAN', color: palette.muted),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            controller: _description,
            enabled: !_submitting,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(color: palette.text),
            decoration: InputDecoration(
              hintText: 'Contoh: Menyelesaikan laporan closing bulanan',
              hintStyle: OvertimeTheme.tileNote.copyWith(color: palette.muted),
              filled: true,
              fillColor: palette.tile,
              contentPadding: const EdgeInsets.all(AppSpacing.md),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
                borderSide: BorderSide(color: palette.tileBorder),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
                borderSide: BorderSide(color: palette.tileBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
                borderSide: const BorderSide(
                  color: OvertimeTheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: OvertimeTheme.primary,
                foregroundColor: OvertimeTheme.white,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: OvertimeTheme.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _submitting ? 'Mengirim...' : 'Kirim Pengajuan',
                style: OvertimeTheme.button,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: OvertimeTheme.tileNote.copyWith(
      color: color,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    ),
  );
}

class _OvertimePalette {
  const _OvertimePalette({
    required this.scaffold,
    required this.background,
    required this.text,
    required this.muted,
    required this.headerButton,
    required this.headerButtonBorder,
    required this.tile,
    required this.tileBorder,
    required this.segment,
    required this.segmentBorder,
    required this.summaryGradient,
    required this.summaryBorder,
    required this.summaryDivider,
    required this.summaryLabel,
    required this.summaryValue,
    required this.stats,
    required this.pay,
    required this.tileTime,
  });

  factory _OvertimePalette.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  static const _dark = _OvertimePalette(
    scaffold: AppColors.darkBackground,
    background: OvertimeTheme.background,
    text: OvertimeTheme.white,
    muted: OvertimeTheme.muted,
    headerButton: OvertimeTheme.surface,
    headerButtonBorder: OvertimeTheme.border,
    tile: OvertimeTheme.surface,
    tileBorder: OvertimeTheme.border,
    segment: OvertimeTheme.surface,
    segmentBorder: OvertimeTheme.border,
    summaryGradient: OvertimeTheme.summaryGradient,
    summaryBorder: OvertimeTheme.summaryBorder,
    summaryDivider: OvertimeTheme.summaryDivider,
    summaryLabel: OvertimeTheme.summaryLabelColor,
    summaryValue: OvertimeTheme.white,
    stats: OvertimeTheme.statsText,
    pay: OvertimeTheme.pay,
    tileTime: OvertimeTheme.tileTimeColor,
  );

  static const _light = _OvertimePalette(
    scaffold: AppColors.lightBackground,
    background: OvertimeTheme.lightBackground,
    text: OvertimeTheme.lightText,
    muted: OvertimeTheme.lightMuted,
    headerButton: OvertimeTheme.lightHeaderButton,
    headerButtonBorder: OvertimeTheme.lightHeaderButton,
    tile: OvertimeTheme.lightTile,
    tileBorder: OvertimeTheme.lightTileBorder,
    segment: OvertimeTheme.lightSegment,
    segmentBorder: OvertimeTheme.lightSegmentBorder,
    summaryGradient: OvertimeTheme.lightSummaryGradient,
    summaryBorder: OvertimeTheme.lightSummaryBorder,
    summaryDivider: OvertimeTheme.lightSummaryDivider,
    summaryLabel: OvertimeTheme.lightSummaryLabel,
    summaryValue: OvertimeTheme.lightText,
    stats: OvertimeTheme.lightStats,
    pay: OvertimeTheme.lightPay,
    tileTime: OvertimeTheme.lightTileTime,
  );

  final Color scaffold;
  final Gradient background;
  final Color text;
  final Color muted;
  final Color headerButton;
  final Color headerButtonBorder;
  final Color tile;
  final Color tileBorder;
  final Color segment;
  final Color segmentBorder;
  final Gradient summaryGradient;
  final Color summaryBorder;
  final Color summaryDivider;
  final Color summaryLabel;
  final Color summaryValue;
  final Color stats;
  final Color pay;
  final Color tileTime;
}

class _Content extends ConsumerWidget {
  const _Content({required this.data});
  final OvertimeState data;

  /// Label tab → kode status backend.
  static const _filters = {
    'Semua': '',
    'Menunggu': 'PENDING',
    'Disetujui': 'APPROVED',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(overtimeProvider.notifier);
    final palette = _OvertimePalette.of(context);
    final totalHours = data.items.fold<double>(
      0,
      (sum, item) => sum + (item.hours ?? 0),
    );
    final totalPay = data.items.fold<double>(
      0,
      (sum, item) => sum + (item.estimatedPay ?? 0),
    );
    final approved = data.items
        .where((item) => _statusKind(item.status) == _Status.approved)
        .length;
    final pending = data.items
        .where((item) => _statusKind(item.status) == _Status.pending)
        .length;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        children: [
          _SummaryCard(
            month: DateFormat('MMMM', 'id_ID').format(DateTime.now()),
            totalHours: _durationLabel(totalHours),
            totalPay: totalPay > 0 ? AppFormatters.rupiah(totalPay) : '-',
            stats:
                '${data.total} pengajuan · '
                '$approved disetujui · $pending menunggu',
          ),
          const SizedBox(height: AppSpacing.md),
          _SegmentedFilter(
            filters: _filters.keys.toList(),
            current: _filters.entries
                .firstWhere(
                  (entry) => entry.value == data.status,
                  orElse: () => _filters.entries.first,
                )
                .key,
            onSelected: (label) => controller.filter(_filters[label] ?? ''),
          ),
          const SizedBox(height: AppSpacing.md),
          if (data.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text(
                'Belum ada pengajuan lembur.',
                textAlign: TextAlign.center,
                style: OvertimeTheme.tileNote.copyWith(
                  fontSize: AppFontSize.body,
                  color: palette.muted,
                ),
              ),
            )
          else
            for (final item in data.items) ...[
              _HistoryCard(
                item: item,
                palette: palette,
                currentUserId: data.currentUserId,
                busy: data.isBusy,
              ),
              const SizedBox(height: AppSpacing.compact),
            ],
          if (data.hasMore)
            TextButton(
              onPressed: controller.loadMore,
              child: const Text('Muat lainnya'),
            ),
        ],
      ),
    );
  }

  String _durationLabel(double hours) {
    final totalMinutes = (hours * 60).round();
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}j';
    return '${h}j ${m}m';
  }
}

enum _Status { pending, approved, rejected, other }

_Status _statusKind(String? value) => switch (OvertimeStatus.parse(value)) {
  OvertimeStatus.approved => _Status.approved,
  OvertimeStatus.rejected => _Status.rejected,
  OvertimeStatus.pending || OvertimeStatus.checkedIn => _Status.pending,
  OvertimeStatus.draft || OvertimeStatus.unknown => _Status.other,
};

bool _isLight(BuildContext context) =>
    Theme.of(context).brightness == Brightness.light;

Color _statusColor(BuildContext context, String? value) {
  final light = _isLight(context);
  return switch (_statusKind(value)) {
    _Status.approved =>
      light ? OvertimeTheme.lightApproved : OvertimeTheme.approved,
    _Status.rejected =>
      light ? OvertimeTheme.lightRejected : OvertimeTheme.rejected,
    _Status.pending =>
      light ? OvertimeTheme.lightPending : OvertimeTheme.pending,
    _Status.other => light ? OvertimeTheme.lightMuted : OvertimeTheme.muted,
  };
}

Color _statusFill(BuildContext context, String? value) {
  if (!_isLight(context)) {
    return _statusColor(context, value).withValues(alpha: 0.18);
  }
  return switch (_statusKind(value)) {
    _Status.approved => OvertimeTheme.lightApprovedFill,
    _Status.rejected => OvertimeTheme.lightRejectedFill,
    _Status.pending => OvertimeTheme.lightPendingFill,
    _Status.other => OvertimeTheme.lightOtherFill,
  };
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.month,
    required this.totalHours,
    required this.totalPay,
    required this.stats,
  });

  final String month;
  final String totalHours;
  final String totalPay;
  final String stats;

  @override
  Widget build(BuildContext context) {
    final palette = _OvertimePalette.of(context);
    final label = OvertimeTheme.summaryLabel.copyWith(
      color: palette.summaryLabel,
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: palette.summaryGradient,
        borderRadius: OvertimeTheme.cardRadius,
        border: Border.fromBorderSide(BorderSide(color: palette.summaryBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total lembur $month', style: label),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      totalHours,
                      style: OvertimeTheme.summaryValue.copyWith(
                        color: palette.summaryValue,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Estimasi upah', style: label),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    totalPay,
                    style: OvertimeTheme.payValue.copyWith(color: palette.pay),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.compact),
          Divider(height: 1, color: palette.summaryDivider),
          const SizedBox(height: AppSpacing.compact),
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 14, color: palette.stats),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  stats,
                  style: OvertimeTheme.stats.copyWith(color: palette.stats),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentedFilter extends StatelessWidget {
  const _SegmentedFilter({
    required this.filters,
    required this.current,
    required this.onSelected,
  });

  final List<String> filters;
  final String current;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = _OvertimePalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.segment,
        borderRadius: OvertimeTheme.pillRadius,
        border: Border.all(color: palette.segmentBorder),
      ),
      child: Row(
        children: [
          for (final label in filters)
            Expanded(
              child: Material(
                color: current == label
                    ? OvertimeTheme.primary
                    : Colors.transparent,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSelected(label),
                  child: SizedBox(
                    height: 34,
                    child: Center(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OvertimeTheme.tab.copyWith(
                          color: current == label
                              ? OvertimeTheme.white
                              : palette.muted,
                          fontWeight: current == label
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({
    required this.item,
    required this.palette,
    required this.currentUserId,
    required this.busy,
  });

  final OvertimeRecord item;
  final _OvertimePalette palette;
  final String currentUserId;
  final bool busy;

  Future<void> _checkOut(BuildContext context, WidgetRef ref) async {
    final attach = await showAppDialog<bool>(
      context,
      const AppDialog(
        title: 'Check Out Lembur',
        message: 'Lampirkan bukti pekerjaan lembur? (opsional)',
        icon: Icons.logout_rounded,
        cancelLabel: 'Tanpa Bukti',
        confirmLabel: 'Pilih File',
      ),
    );
    if (attach == null || !context.mounted) return;
    String? proofPath;
    if (attach) {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );
      proofPath = picked?.path;
      if (proofPath == null || !context.mounted) return;
    }
    final result = await ref
        .read(overtimeProvider.notifier)
        .checkOut(
          item,
          (args) => _verifyFace(context, args),
          proofPath: proofPath,
        );
    if (context.mounted) _notify(context, result);
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final reason = TextEditingController();
    final confirmed = await showAppDialog<bool>(
      context,
      AppDialog(
        title: 'Tolak Lembur',
        message: 'Tuliskan alasan penolakan pengajuan ini.',
        icon: Icons.close_rounded,
        tone: AppDialogTone.danger,
        confirmLabel: 'Tolak',
        content: TextField(
          controller: reason,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Alasan penolakan'),
        ),
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (confirmed != true || !context.mounted) return;
    final result = await ref
        .read(overtimeProvider.notifier)
        .decide(item, approve: false, reason: text);
    if (context.mounted) _notify(context, result);
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref) {
    final controller = ref.read(overtimeProvider.notifier);
    Widget button(
      String label,
      IconData icon,
      VoidCallback onPressed, {
      bool danger = false,
    }) {
      final color = danger ? AppColors.danger : OvertimeTheme.primary;
      return Expanded(
        flex: danger ? 2 : 3,
        child: SizedBox(
          height: 44,
          child: FilledButton.icon(
            onPressed: busy ? null : onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            style: FilledButton.styleFrom(
              backgroundColor: danger ? color.withValues(alpha: 0.14) : color,
              foregroundColor: danger ? color : OvertimeTheme.white,
              disabledBackgroundColor: color.withValues(alpha: 0.08),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.medium),
                side: danger
                    ? BorderSide(color: color.withValues(alpha: 0.35))
                    : BorderSide.none,
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );
    }

    return [
      if (item.canCheckIn(currentUserId))
        button('Check In Lembur', Icons.login_rounded, () async {
          final result = await controller.checkIn(
            item,
            (args) => _verifyFace(context, args),
          );
          if (context.mounted) _notify(context, result);
        }),
      if (item.canCheckOut(currentUserId))
        button(
          'Check Out Lembur',
          Icons.logout_rounded,
          () => _checkOut(context, ref),
        ),
      if (item.canDecide(currentUserId)) ...[
        button('Setujui', Icons.check_rounded, () async {
          // Backend mewajibkan metode bayar saat persetujuan terakhir.
          final payMethod = await showAppChoiceDialog<String>(
            context,
            title: 'Metode Pembayaran Lembur',
            icon: Icons.payments_outlined,
            options: const [
              AppDialogOption(
                value: 'PER_HOUR',
                label: 'Per jam',
                icon: Icons.schedule_rounded,
              ),
              AppDialogOption(
                value: 'PER_DAY',
                label: 'Per hari',
                icon: Icons.calendar_today_rounded,
              ),
            ],
          );
          if (payMethod == null) return;
          final result = await controller.decide(
            item,
            approve: true,
            payMethod: payMethod,
          );
          if (context.mounted) _notify(context, result);
        }),
        button(
          'Tolak',
          Icons.close_rounded,
          () => _reject(context, ref),
          danger: true,
        ),
      ],
    ];
  }

  bool get _canDelete =>
      item.isOwnedBy(currentUserId) && item.statusKind == OvertimeStatus.draft;

  Future<bool> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Batalkan Lembur?',
      message:
          'Pengajuan lembur draft ini akan dihapus dan '
          'tidak dapat dikembalikan.',
      icon: Icons.delete_outline_rounded,
      tone: AppDialogTone.danger,
      cancelLabel: 'Tidak',
      confirmLabel: 'Ya, Hapus',
    );
    if (!confirmed || !context.mounted) return false;
    final result = await ref.read(overtimeProvider.notifier).delete(item);
    if (context.mounted) _notify(context, result);
    return result.ok;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _buildCard(context, ref);
    if (!_canDelete || busy) return card;
    return Dismissible(
      key: ValueKey('overtime-${item.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context, ref),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.85),
          borderRadius: OvertimeTheme.tileRadius,
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            Icon(Icons.delete_outline_rounded, color: OvertimeTheme.white),
            Text(
              'Hapus',
              style: TextStyle(
                color: OvertimeTheme.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      child: card,
    );
  }

  Widget _buildCard(BuildContext context, WidgetRef ref) {
    final actions = _actions(context, ref);
    final showName =
        item.employeeName != null && !item.isOwnedBy(currentUserId);
    final statusColor = _statusColor(context, item.status);
    final statusFill = _statusFill(context, item.status);
    final range =
        '${AppFormatters.shortTime(item.startAt)} – '
        '${AppFormatters.shortTime(item.endAt)} · ${_durationLabel(item.hours)}';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: OvertimeTheme.tileRadius,
        border: Border.all(color: palette.tileBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: OvertimeTheme.iconRadius,
                  color: statusFill,
                ),
                child: Icon(Icons.timer_outlined, color: statusColor, size: 18),
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.date == null
                          ? 'Tanggal belum tersedia'
                          : DateFormat(
                              'EEEE, d MMM yyyy',
                              'id_ID',
                            ).format(item.date!),
                      style: OvertimeTheme.tileTitle.copyWith(
                        color: palette.text,
                      ),
                    ),
                    if (showName) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.employeeName!,
                        style: OvertimeTheme.tileNote.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      range,
                      style: OvertimeTheme.tileTime.copyWith(
                        color: palette.tileTime,
                      ),
                    ),
                    if (item.note case final note?) ...[
                      const SizedBox(height: 4),
                      Text(
                        note,
                        style: OvertimeTheme.tileNote.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                    if (item.rejectReason case final reason?) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Alasan: $reason',
                        style: OvertimeTheme.tileNote.copyWith(
                          color: _statusColor(context, item.status),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: statusFill,
                  borderRadius: OvertimeTheme.pillRadius,
                ),
                child: Text(
                  item.statusLabel,
                  style: OvertimeTheme.status.copyWith(color: statusColor),
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.compact),
            Row(spacing: AppSpacing.xs, children: actions),
          ],
          if (_canDelete) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                Icon(Icons.swipe_left_rounded, size: 14, color: palette.muted),
                Text(
                  'Geser ke kiri untuk membatalkan',
                  style: OvertimeTheme.tileNote.copyWith(color: palette.muted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _durationLabel(double? hours) {
    if (hours == null) return '-';
    final totalMinutes = (hours * 60).round();
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return '${h}j ${m.toString().padLeft(2, '0')}m';
  }
}
