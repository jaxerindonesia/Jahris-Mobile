import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/reimburse_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/list_states.dart';
import '../../core/widgets/module_scaffold.dart';
import '../../core/widgets/status_chip.dart';
import '../auth/provider.dart';
import 'model.dart';
import 'provider.dart';

class ReimburseView extends ConsumerWidget {
  const ReimburseView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(reimburseProvider);
    final filteredItems = ref.watch(filteredReimbursementsProvider);
    final palette = _ReimbursePalette.of(context);
    return Scaffold(
      backgroundColor: palette.scaffold,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.background),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: _ReimburseHeader(),
              ),
              Expanded(
                child: value.when(
                  loading: () => const ListLoading(),
                  error: (error, _) => ListError(
                    message: networkErrorMessage(
                      error,
                      fallback: 'Data reimburse gagal dimuat.',
                    ),
                    onRetry: () => ref.invalidate(reimburseProvider),
                  ),
                  data: (data) => _ReimburseContent(
                    data: data,
                    visibleItems: filteredItems,
                  ),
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
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ReimburseTheme.primary,
                      foregroundColor: ReimburseTheme.white,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      backgroundColor: AppColors.transparent,
                      builder: (_) => const _ReimburseForm(),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text(
                      'Ajukan Reimburse',
                      style: ReimburseTheme.button,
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
}

class _ReimbursePalette {
  const _ReimbursePalette({
    required this.scaffold,
    required this.background,
    required this.text,
    required this.surface,
    required this.border,
  });

  factory _ReimbursePalette.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const _ReimbursePalette(
          scaffold: AppColors.darkBackground,
          background: ReimburseTheme.background,
          text: ReimburseTheme.white,
          surface: ReimburseTheme.surface,
          border: ReimburseTheme.border,
        )
      : const _ReimbursePalette(
          scaffold: AppColors.lightBackground,
          background: null,
          text: AppColors.lightText,
          surface: AppColors.lightSurface,
          border: AppColors.lightBorder,
        );

  final Color scaffold;
  final Gradient? background;
  final Color text;
  final Color surface;
  final Color border;
}

class _ReimburseHeader extends StatelessWidget {
  const _ReimburseHeader();

  @override
  Widget build(BuildContext context) {
    final palette = _ReimbursePalette.of(context);
    return Row(
      children: [
        Tooltip(
          message: 'Kembali',
          child: Material(
            color: palette.surface,
            shape: CircleBorder(side: BorderSide(color: palette.border)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () =>
                  context.canPop() ? context.pop() : context.go('/dashboard'),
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
            'Reimburse',
            textAlign: TextAlign.center,
            style: ReimburseTheme.title.copyWith(color: palette.text),
          ),
        ),
        const SizedBox(width: 36),
      ],
    );
  }
}

class _ReimburseContent extends ConsumerWidget {
  const _ReimburseContent({required this.data, required this.visibleItems});

  final ReimburseState data;
  final List<Reimbursement> visibleItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(reimburseProvider.notifier);
    final palette = _ReimbursePalette.of(context);
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Row(
            children: [
              Expanded(
                child: _Summary(
                  icon: Icons.check_rounded,
                  label: 'Disetujui',
                  amount: data.summary.approved,
                  color: ReimburseTheme.approved,
                ),
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: _Summary(
                  icon: Icons.schedule_rounded,
                  label: 'Menunggu',
                  amount: data.summary.pending,
                  color: ReimburseTheme.pending,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const _CategoryFilters(),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Riwayat Pengajuan',
            style: ReimburseTheme.section.copyWith(color: palette.text),
          ),
          const SizedBox(height: AppSpacing.compact),
          if (data.message case final message?) ...[
            Text(
              message,
              textAlign: TextAlign.center,
              style: ReimburseTheme.rowDate,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (visibleItems.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text(
                'Belum ada klaim reimburse.',
                textAlign: TextAlign.center,
                style: ReimburseTheme.rowDate,
              ),
            )
          else ...[
            for (final item in visibleItems) ...[
              _ReimburseCard(item: item),
              const SizedBox(height: AppSpacing.sm + 2),
            ],
            if (data.hasMore)
              TextButton(
                onPressed: controller.loadMore,
                child: const Text('Muat lainnya'),
              ),
          ],
        ],
      ),
    );
  }
}

class _CategoryFilters extends ConsumerWidget {
  const _CategoryFilters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(reimburseCategoryFilterProvider);
    final palette = _ReimbursePalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in const [
            'Semua',
            'Transport',
            'Makan',
            'Kesehatan',
          ]) ...[
            Material(
              color: selected == category
                  ? ReimburseTheme.primary
                  : palette.surface,
              shape: StadiumBorder(
                side: BorderSide(
                  color: selected == category
                      ? ReimburseTheme.primary
                      : palette.border,
                ),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => ref
                    .read(reimburseCategoryFilterProvider.notifier)
                    .select(category),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    category,
                    style: ReimburseTheme.chip.copyWith(
                      color: selected == category
                          ? ReimburseTheme.white
                          : palette.text.withValues(alpha: 0.8),
                      fontWeight: selected == category
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
  });
  final IconData icon;
  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = _ReimbursePalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: dark ? ReimburseTheme.summaryGradient : null,
        color: dark ? null : palette.surface,
        borderRadius: ReimburseTheme.cardRadius,
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: const BorderRadius.all(Radius.circular(7)),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(label, style: ReimburseTheme.summaryLabel),
            ],
          ),
          const SizedBox(height: AppSpacing.compact),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              AppFormatters.rupiah(amount),
              maxLines: 1,
              style: ReimburseTheme.summaryValue.copyWith(
                color: color.readable(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReimburseCard extends StatelessWidget {
  const _ReimburseCard({required this.item});

  final Reimbursement item;

  @override
  Widget build(BuildContext context) {
    final palette = _ReimbursePalette.of(context);
    final statusColor = _statusColor(item.status);
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: ReimburseTheme.cardRadius,
        side: BorderSide(color: palette.border),
      ),
      child: InkWell(
        onTap: () => context.push('/reimburse/detail/${item.id}'),
        customBorder: const RoundedRectangleBorder(
          borderRadius: ReimburseTheme.cardRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.compact),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? ReimburseTheme.iconFill
                      : ReimburseTheme.primary.withValues(alpha: 0.1),
                  borderRadius: ReimburseTheme.iconRadius,
                ),
                child: Icon(
                  _categoryIcon(item.category, item.description),
                  color: Theme.of(context).brightness == Brightness.dark
                      ? ReimburseTheme.icon
                      : ReimburseTheme.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ReimburseTheme.rowTitle.copyWith(
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('d MMM yyyy', 'id_ID').format(item.date),
                      style: ReimburseTheme.rowDate,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppFormatters.rupiah(item.amount),
                    style: ReimburseTheme.amount.copyWith(color: palette.text),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: ReimburseTheme.pillRadius,
                    ),
                    child: Text(
                      item.status,
                      style: ReimburseTheme.status.copyWith(
                        color: statusColor.readable(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    final value = status.toLowerCase();
    if (value.contains('setuju') || value.contains('bayar')) {
      return ReimburseTheme.approved;
    }
    if (value.contains('tolak')) return ReimburseTheme.rejected;
    if (value.contains('tunggu')) return ReimburseTheme.pending;
    return ReimburseTheme.muted;
  }

  IconData _categoryIcon(String category, String description) {
    final value = '$category $description'.toLowerCase();
    if (value.contains('transport') ||
        value.contains('parkir') ||
        value.contains('tol')) {
      return Icons.directions_car_outlined;
    }
    if (value.contains('konsumsi') || value.contains('makan')) {
      return Icons.local_cafe_outlined;
    }
    if (value.contains('kesehatan') ||
        value.contains('obat') ||
        value.contains('klinik')) {
      return Icons.add_box_outlined;
    }
    if (value.contains('akomodasi') || value.contains('hotel')) {
      return Icons.hotel_outlined;
    }
    if (value.contains('peralatan')) return Icons.handyman_outlined;
    if (value.contains('komunikasi') || value.contains('pulsa')) {
      return Icons.phone_android_outlined;
    }
    return Icons.receipt_long_outlined;
  }
}

class ReimburseDetailView extends ConsumerWidget {
  const ReimburseDetailView({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(reimburseDetailProvider(id));
    final role = ref.watch(authProvider).user?.role.toLowerCase() ?? '';
    final canApprove =
        role.contains('admin') ||
        role.contains('atasan') ||
        role.contains('manager');
    return ModuleScaffold(
      title: 'Detail Reimburse',
      body: value.when(
        loading: () => const ListLoading(itemCount: 2),
        error: (error, _) => ListError(
          message: networkErrorMessage(
            error,
            fallback: 'Detail reimburse gagal dimuat.',
          ),
          onRetry: () => ref.invalidate(reimburseDetailProvider(id)),
        ),
        data: (item) => ListView(
          children: [
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.category,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      StatusChip(label: item.status),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _Detail(label: 'Karyawan', value: item.employeeName),
                  _Detail(
                    label: 'Nominal',
                    value: AppFormatters.rupiah(item.amount),
                  ),
                  _Detail(
                    label: 'Tanggal',
                    value: AppFormatters.date(item.date),
                  ),
                  _Detail(label: 'Keterangan', value: item.description),
                  if (item.receiptPath != null)
                    _Detail(
                      label: 'Foto struk',
                      value: item.receiptPath!.split(RegExp(r'[/\\]')).last,
                    ),
                  if (item.approvalNote != null)
                    _Detail(label: 'Catatan', value: item.approvalNote!),
                ],
              ),
            ),
            if (canApprove && item.status == 'Menunggu') ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _decide(context, ref, item, false),
                      child: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _decide(context, ref, item, true),
                      child: const Text('Setujui'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    Reimbursement item,
    bool approve,
  ) async {
    var note = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? 'Setujui reimburse?' : 'Tolak reimburse?'),
        content: TextField(
          onChanged: (value) => note = value,
          decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(approve ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref
          .read(reimburseProvider.notifier)
          .decide(item.id, approve: approve, note: note.trim());
    }
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: AppSpacing.xs),
        Text(value),
      ],
    ),
  );
}

class _FormPalette {
  const _FormPalette({
    required this.sheet,
    required this.field,
    required this.fieldBorder,
    required this.handle,
    required this.text,
    required this.muted,
    required this.iconFill,
  });

  factory _FormPalette.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const _FormPalette(
          sheet: ReimburseTheme.sheet,
          field: ReimburseTheme.sheetField,
          fieldBorder: ReimburseTheme.sheetFieldBorder,
          handle: ReimburseTheme.sheetHandle,
          text: ReimburseTheme.white,
          muted: ReimburseTheme.muted,
          iconFill: ReimburseTheme.iconFill,
        )
      : const _FormPalette(
          sheet: ReimburseTheme.lightSheet,
          field: ReimburseTheme.lightSheetField,
          fieldBorder: ReimburseTheme.lightSheetFieldBorder,
          handle: ReimburseTheme.lightSheetHandle,
          text: AppColors.lightText,
          muted: AppColors.lightMuted,
          iconFill: ReimburseTheme.lightIconFill,
        );

  final Color sheet;
  final Color field;
  final Color fieldBorder;
  final Color handle;
  final Color text;
  final Color muted;
  final Color iconFill;
}

class _ReimburseForm extends ConsumerStatefulWidget {
  const _ReimburseForm();

  @override
  ConsumerState<_ReimburseForm> createState() => _ReimburseFormState();
}

class _ReimburseFormState extends ConsumerState<_ReimburseForm> {
  static const _categories = <(String, IconData)>[
    // Harus sama persis dengan pilihan kategori di web; server menolak
    // nama lain ("Pilih kategori pada rincian 1").
    ('Transportasi', Icons.directions_car_rounded),
    ('Akomodasi', Icons.hotel_rounded),
    ('Makan & Minum', Icons.restaurant_rounded),
    ('Kesehatan', Icons.medical_services_rounded),
    ('Peralatan Kerja', Icons.handyman_rounded),
    ('Komunikasi', Icons.phone_android_rounded),
    ('Lainnya', Icons.more_horiz_rounded),
  ];
  static const _quickAmounts = <int>[50000, 100000, 250000, 500000];

  final _amountController = TextEditingController();
  final _amountFormat = NumberFormat.decimalPattern('id_ID');

  String _category = _categories.first.$1;
  int _amount = 0;
  DateTime _date = DateTime.now();
  String _description = '';
  String? _receiptPath;
  String _bankName = '';
  String _accountNumber = '';
  bool _submitting = false;

  bool get _descriptionValid => _description.trim().length >= 5;
  bool get _bankValid => _bankName.trim().length >= 2;
  bool get _accountValid => _accountNumber.trim().length >= 5;

  bool get _isValid =>
      _amount > 0 &&
      _descriptionValid &&
      _bankValid &&
      _accountValid &&
      _receiptPath != null;

  int get _filledSteps =>
      1 +
      (_amount > 0 ? 1 : 0) +
      (_descriptionValid ? 1 : 0) +
      (_bankValid ? 1 : 0) +
      (_accountValid ? 1 : 0) +
      (_receiptPath != null ? 1 : 0);

  Widget _plainField({
    required _FormPalette palette,
    required bool valid,
    required String hint,
    required ValueChanged<String> onChanged,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
  }) => _FieldBox(
    palette: palette,
    highlight: valid,
    child: TextField(
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      inputFormatters: formatters,
      style: ReimburseTheme.fieldValue.copyWith(
        color: palette.text,
        fontWeight: FontWeight.w500,
      ),
      cursorColor: ReimburseTheme.primary,
      decoration: InputDecoration(
        isCollapsed: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        hintText: hint,
        hintStyle: ReimburseTheme.fieldHint.copyWith(
          color: palette.muted,
          fontSize: 14,
        ),
      ),
      onChanged: onChanged,
    ),
  );

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _setQuickAmount(int value) {
    final text = _amountFormat.format(value);
    _amountController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _amount = value);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: _date,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickReceipt() async {
    final palette = _FormPalette.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: palette.sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: ReimburseTheme.sheetRadius,
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.handle,
                    borderRadius: ReimburseTheme.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Unggah Struk',
                style: ReimburseTheme.sheetTitle.copyWith(color: palette.text),
              ),
              const SizedBox(height: 4),
              Text(
                'Pastikan nominal dan tanggal pada struk terlihat jelas.',
                style: ReimburseTheme.sheetSubtitle.copyWith(
                  color: palette.muted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SourceOption(
                icon: Icons.photo_camera_rounded,
                label: 'Ambil Foto',
                caption: 'Foto struk langsung dengan kamera',
                palette: palette,
                onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
              ),
              const SizedBox(height: AppSpacing.sm),
              _SourceOption(
                icon: Icons.photo_library_rounded,
                label: 'Pilih dari Galeri',
                caption: 'Gunakan foto struk yang sudah ada',
                palette: palette,
                onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: Text(
                  'Batal',
                  style: ReimburseTheme.fieldValue.copyWith(
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;
    final photo = await ImagePicker().pickImage(
      source: source,
      imageQuality: 80,
    );
    if (photo != null && mounted) setState(() => _receiptPath = photo.path);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting) return;
    if (!_isValid) {
      final missing = [
        if (_amount <= 0) 'nominal',
        if (!_descriptionValid) 'keterangan (min. 5 huruf)',
        if (!_bankValid) 'bank tujuan',
        if (!_accountValid) 'no. rekening',
        if (_receiptPath == null) 'foto struk',
      ];
      showAppSnackBar(
        context,
        'Lengkapi dulu: ${missing.join(', ')}.',
        type: AppSnackType.error,
      );
      return;
    }
    setState(() => _submitting = true);
    final ok = await ref
        .read(reimburseProvider.notifier)
        .submit(
          category: _category,
          amount: _amount,
          date: _date,
          description: _description,
          receiptPath: _receiptPath,
          bankName: _bankName,
          accountNumber: _accountNumber,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      showAppSnackBar(
        context,
        'Pengajuan reimburse berhasil dikirim.',
        type: AppSnackType.success,
      );
      Navigator.pop(context);
      return;
    }
    showAppSnackBar(
      context,
      ref.read(reimburseProvider).value?.message ??
          'Reimburse gagal diajukan. Coba lagi.',
      type: AppSnackType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _FormPalette.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final selectedDay = DateUtils.dateOnly(_date);
    return Container(
      decoration: BoxDecoration(
        color: palette.sheet,
        borderRadius: ReimburseTheme.sheetRadius,
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.compact,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.handle,
                    borderRadius: ReimburseTheme.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _FormHeader(
                palette: palette,
                filled: _filledSteps,
                total: 6,
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: AppSpacing.xl),

              // ---------- Kategori ----------
              _FieldLabel('Kategori', palette: palette),
              SizedBox(
                height: 88,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.stylus,
                      PointerDeviceKind.invertedStylus,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  child: ListView.separated(
                    key: const ValueKey('reimburse-category-list'),
                    primary: false,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final (label, icon) = _categories[index];
                      return _CategoryTile(
                        label: label,
                        icon: icon,
                        selected: label == _category,
                        palette: palette,
                        onTap: () => setState(() => _category = label),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ---------- Nominal ----------
              _FieldLabel('Nominal', palette: palette),
              _FieldBox(
                palette: palette,
                highlight: _amount > 0,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Baseline agar "Rp" dan angka sejajar di garis dasar.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          'Rp',
                          style: ReimburseTheme.amountInput.copyWith(
                            color: _amount > 0
                                ? ReimburseTheme.primary
                                : palette.muted,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: _amountController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [_ThousandsFormatter()],
                            style: ReimburseTheme.amountInput.copyWith(
                              color: palette.text,
                            ),
                            cursorColor: ReimburseTheme.primary,
                            decoration: InputDecoration(
                              isCollapsed: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText: '0',
                              hintStyle: ReimburseTheme.amountInput.copyWith(
                                color: palette.muted.withValues(alpha: 0.5),
                              ),
                            ),
                            onChanged: (value) => setState(
                              () => _amount =
                                  int.tryParse(
                                    value.replaceAll(RegExp(r'[^0-9]'), ''),
                                  ) ??
                                  0,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.compact),
                    Divider(height: 1, color: palette.fieldBorder),
                    const SizedBox(height: AppSpacing.compact),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final value in _quickAmounts)
                          _QuickChip(
                            label: '${value ~/ 1000}rb',
                            selected: _amount == value,
                            palette: palette,
                            onTap: () => _setQuickAmount(value),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ---------- Tanggal ----------
              _FieldLabel('Tanggal pengeluaran', palette: palette),
              Row(
                children: [
                  _QuickChip(
                    label: 'Hari ini',
                    selected: selectedDay == today,
                    palette: palette,
                    onTap: () => setState(() => _date = today),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _QuickChip(
                    label: 'Kemarin',
                    selected: selectedDay == yesterday,
                    palette: palette,
                    onTap: () => setState(() => _date = yesterday),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _TapTile(
                palette: palette,
                icon: Icons.calendar_month_rounded,
                title: DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(_date),
                subtitle: 'Ketuk untuk pilih tanggal lain',
                trailing: Icons.chevron_right_rounded,
                onTap: _pickDate,
              ),
              const SizedBox(height: AppSpacing.lg),

              // ---------- Keterangan ----------
              Row(
                children: [
                  Expanded(child: _FieldLabel('Keterangan', palette: palette)),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _descriptionValid
                          ? const Icon(
                              Icons.check_circle_rounded,
                              key: ValueKey('ok'),
                              size: 16,
                              color: ReimburseTheme.approved,
                            )
                          : Text(
                              '${_description.trim().length}/5',
                              key: const ValueKey('count'),
                              style: ReimburseTheme.fieldHint.copyWith(
                                color: palette.muted,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
              _FieldBox(
                palette: palette,
                highlight: _descriptionValid,
                child: TextField(
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  style: ReimburseTheme.fieldValue.copyWith(
                    color: palette.text,
                    fontWeight: FontWeight.w500,
                  ),
                  cursorColor: ReimburseTheme.primary,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: 'Contoh: Taksi ke kantor klien PT ABC',
                    hintStyle: ReimburseTheme.fieldHint.copyWith(
                      color: palette.muted,
                      fontSize: 14,
                    ),
                  ),
                  onChanged: (value) => setState(() => _description = value),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ---------- Rekening tujuan ----------
              _FieldLabel('Bank tujuan', palette: palette),
              _plainField(
                palette: palette,
                valid: _bankValid,
                hint: 'Contoh: BCA',
                capitalization: TextCapitalization.characters,
                onChanged: (value) => setState(() => _bankName = value),
              ),
              const SizedBox(height: AppSpacing.lg),
              _FieldLabel('No. rekening', palette: palette),
              _plainField(
                palette: palette,
                valid: _accountValid,
                hint: 'Contoh: 1234567890',
                keyboardType: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) => setState(() => _accountNumber = value),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ---------- Struk ----------
              _FieldLabel('Bukti / Foto struk', palette: palette),
              _ReceiptPicker(
                palette: palette,
                path: _receiptPath,
                onTap: _pickReceipt,
                onRemove: () => setState(() => _receiptPath = null),
              ),
              const SizedBox(height: AppSpacing.xl),

              // ---------- Kirim ----------
              _SubmitButton(
                enabled: _isValid && !_submitting,
                submitting: _submitting,
                amountLabel: _amount > 0
                    ? 'Rp ${_amountFormat.format(_amount)}'
                    : null,
                onPressed: _submit,
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: _isValid
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          'Isi nominal, keterangan (min. 5 huruf), dan foto '
                          'struk.',
                          textAlign: TextAlign.center,
                          style: ReimburseTheme.fieldHint.copyWith(
                            color: palette.muted,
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
}

class _FormHeader extends StatelessWidget {
  const _FormHeader({
    required this.palette,
    required this.filled,
    required this.total,
    required this.onClose,
  });

  final _FormPalette palette;
  final int filled;
  final int total;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Container(
            width: AppSizes.avatar,
            height: AppSizes.avatar,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ReimburseTheme.primary,
                  ReimburseTheme.primary.withValues(alpha: 0.6),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: ReimburseTheme.iconRadius,
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: ReimburseTheme.white,
              size: AppSizes.icon,
            ),
          ),
          const SizedBox(width: AppSpacing.compact),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ajukan Reimburse',
                  style: ReimburseTheme.sheetTitle.copyWith(
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Lengkapi data pengeluaran Anda',
                  style: ReimburseTheme.sheetSubtitle.copyWith(
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Tutup',
            style: IconButton.styleFrom(
              backgroundColor: palette.field,
              foregroundColor: palette.text,
            ),
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: ReimburseTheme.pillRadius,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: filled / total),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  backgroundColor: palette.field,
                  color: filled == total
                      ? ReimburseTheme.approved
                      : ReimburseTheme.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.compact),
          Text(
            '$filled/$total terisi',
            style: ReimburseTheme.fieldHint.copyWith(
              color: filled == total ? ReimburseTheme.approved : palette.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ],
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final _FormPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: AnimatedScale(
      scale: selected ? 1 : 0.95,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        width: 92,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.compact),
        decoration: BoxDecoration(
          color: selected
              ? ReimburseTheme.primary.withValues(alpha: 0.16)
              : palette.field,
          borderRadius: ReimburseTheme.fieldRadius,
          border: Border.all(
            color: selected ? ReimburseTheme.primary : palette.fieldBorder,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected ? ReimburseTheme.primary : palette.iconFill,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: AppSizes.iconSmall,
                color: selected ? ReimburseTheme.white : palette.muted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ReimburseTheme.chip.copyWith(
                fontSize: 12,
                color: selected ? palette.text : palette.muted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final _FormPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.compact,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: selected ? ReimburseTheme.primary : palette.iconFill,
        borderRadius: ReimburseTheme.pillRadius,
        border: Border.all(
          color: selected ? ReimburseTheme.primary : palette.fieldBorder,
        ),
      ),
      child: Text(
        label,
        style: ReimburseTheme.chip.copyWith(
          fontSize: 12,
          color: selected ? ReimburseTheme.white : palette.text,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {required this.palette});

  final String text;
  final _FormPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(
      text.toUpperCase(),
      style: ReimburseTheme.fieldLabel.copyWith(
        color: palette.muted,
        fontSize: 11,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// Kotak input yang menyala biru saat fokus dan hijau tipis saat valid.
class _FieldBox extends StatefulWidget {
  const _FieldBox({
    required this.palette,
    required this.child,
    this.highlight = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: 14,
    ),
  });

  final _FormPalette palette;
  final Widget child;
  final bool highlight;
  final EdgeInsets padding;

  @override
  State<_FieldBox> createState() => _FieldBoxState();
}

class _FieldBoxState extends State<_FieldBox> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final borderColor = _focused
        ? ReimburseTheme.primary
        : widget.highlight
        ? ReimburseTheme.approved.withValues(alpha: 0.5)
        : widget.palette.fieldBorder;
    return Focus(
      skipTraversal: true,
      onFocusChange: (value) => setState(() => _focused = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: widget.padding,
        decoration: BoxDecoration(
          color: widget.palette.field,
          borderRadius: ReimburseTheme.fieldRadius,
          border: Border.all(color: borderColor, width: _focused ? 1.6 : 1),
          boxShadow: _focused
              ? [
                  BoxShadow(
                    color: ReimburseTheme.primary.withValues(alpha: 0.25),
                    blurRadius: 16,
                  ),
                ]
              : const [],
        ),
        child: widget.child,
      ),
    );
  }
}

class _TapTile extends StatelessWidget {
  const _TapTile({
    required this.palette,
    required this.icon,
    required this.title,
    required this.trailing,
    required this.onTap,
    this.subtitle,
  });

  final _FormPalette palette;
  final IconData icon;
  final String title;
  final String? subtitle;
  final IconData trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: palette.field,
    shape: RoundedRectangleBorder(
      borderRadius: ReimburseTheme.fieldRadius,
      side: BorderSide(color: palette.fieldBorder),
    ),
    child: InkWell(
      customBorder: const RoundedRectangleBorder(
        borderRadius: ReimburseTheme.fieldRadius,
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.compact),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: palette.iconFill,
                borderRadius: ReimburseTheme.iconRadius,
              ),
              child: Icon(icon, size: 20, color: ReimburseTheme.primary),
            ),
            const SizedBox(width: AppSpacing.compact),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ReimburseTheme.fieldValue.copyWith(
                      color: palette.text,
                    ),
                  ),
                  if (subtitle case final value?) ...[
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: ReimburseTheme.fieldHint.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(trailing, size: 20, color: palette.muted),
          ],
        ),
      ),
    ),
  );
}

/// Area unggah struk: kotak putus-putus saat kosong, pratinjau foto saat
/// sudah dipilih.
class _ReceiptPicker extends StatelessWidget {
  const _ReceiptPicker({
    required this.palette,
    required this.path,
    required this.onTap,
    required this.onRemove,
  });

  final _FormPalette palette;
  final String? path;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final current = path;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: animation, child: child),
      ),
      child: current == null ? _empty(context) : _preview(context, current),
    );
  }

  Widget _empty(BuildContext context) => Material(
    key: const ValueKey('empty'),
    color: ReimburseTheme.primary.withValues(alpha: 0.06),
    shape: RoundedRectangleBorder(
      borderRadius: ReimburseTheme.fieldRadius,
      side: BorderSide(
        color: ReimburseTheme.primary.withValues(alpha: 0.45),
        width: 1.4,
      ),
    ),
    child: InkWell(
      customBorder: const RoundedRectangleBorder(
        borderRadius: ReimburseTheme.fieldRadius,
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: ReimburseTheme.primary.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_a_photo_rounded,
                color: ReimburseTheme.primary,
                size: AppSizes.icon,
              ),
            ),
            const SizedBox(height: AppSpacing.compact),
            Text(
              'Unggah foto struk',
              style: ReimburseTheme.fieldValue.copyWith(color: palette.text),
            ),
            const SizedBox(height: 2),
            Text(
              'Ambil dari kamera atau galeri',
              style: ReimburseTheme.fieldHint.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _preview(BuildContext context, String current) {
    final name = current.split(RegExp(r'[/\\]')).last;
    return Container(
      key: ValueKey(current),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: palette.field,
        borderRadius: ReimburseTheme.fieldRadius,
        border: Border.all(
          color: ReimburseTheme.approved.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: ReimburseTheme.iconRadius,
            child: SizedBox.square(
              dimension: 64,
              child: kIsWeb
                  ? Image.network(current, fit: BoxFit.cover)
                  : Image.file(File(current), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: AppSpacing.compact),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: ReimburseTheme.approved,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Struk terlampir',
                      style: ReimburseTheme.fieldValue.copyWith(
                        color: palette.text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ReimburseTheme.fieldHint.copyWith(
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ganti',
            onPressed: onTap,
            icon: Icon(Icons.edit_rounded, size: 20, color: palette.muted),
          ),
          IconButton(
            tooltip: 'Hapus',
            onPressed: onRemove,
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: ReimburseTheme.rejected,
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.enabled,
    required this.submitting,
    required this.amountLabel,
    required this.onPressed,
  });

  final bool enabled;
  final bool submitting;
  final String? amountLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 250),
    opacity: enabled || submitting ? 1 : 0.45,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            ReimburseTheme.primary,
            ReimburseTheme.primary.withValues(alpha: 0.75),
          ],
        ),
        borderRadius: ReimburseTheme.pillRadius,
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: ReimburseTheme.primary.withValues(alpha: 0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: submitting ? null : onPressed,
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (submitting)
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ReimburseTheme.white,
                    ),
                  )
                else
                  const Icon(
                    Icons.send_rounded,
                    size: 18,
                    color: ReimburseTheme.white,
                  ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  submitting
                      ? 'Mengirim...'
                      : amountLabel == null
                      ? 'Kirim Pengajuan'
                      : 'Kirim Pengajuan · $amountLabel',
                  style: ReimburseTheme.button.copyWith(
                    color: ReimburseTheme.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _SourceOption extends StatelessWidget {
  const _SourceOption({
    required this.icon,
    required this.label,
    required this.caption,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String caption;
  final _FormPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: palette.field,
    shape: RoundedRectangleBorder(
      borderRadius: ReimburseTheme.fieldRadius,
      side: BorderSide(color: palette.fieldBorder),
    ),
    child: InkWell(
      customBorder: const RoundedRectangleBorder(
        borderRadius: ReimburseTheme.fieldRadius,
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.compact),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: palette.iconFill,
                borderRadius: ReimburseTheme.iconRadius,
              ),
              child: Icon(icon, size: 22, color: ReimburseTheme.primary),
            ),
            const SizedBox(width: AppSpacing.compact),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: ReimburseTheme.fieldValue.copyWith(
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    style: ReimburseTheme.fieldHint.copyWith(
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.muted),
          ],
        ),
      ),
    ),
  );
}

/// Memformat input angka menjadi 1.250.000 (locale id_ID).
class _ThousandsFormatter extends TextInputFormatter {
  final _format = NumberFormat.decimalPattern('id_ID');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final number =
        int.tryParse(digits.length > 12 ? digits.substring(0, 12) : digits) ??
        0;
    final text = _format.format(number);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
