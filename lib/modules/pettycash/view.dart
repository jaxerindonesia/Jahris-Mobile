import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/petty_cash_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/list_states.dart';
import 'model.dart';
import 'provider.dart';

class PettyCashView extends ConsumerWidget {
  const PettyCashView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(pettyCashProvider);
    final palette = _PettyCashPalette.of(context);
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
                child: _Header(),
              ),
              Expanded(
                child: value.when(
                  loading: () => const ListLoading(),
                  error: (error, _) => ListError(
                    message: networkErrorMessage(
                      error,
                      fallback: 'Data kas kecil gagal dimuat.',
                    ),
                    onRetry: () => ref.invalidate(pettyCashProvider),
                  ),
                  data: (data) => _Content(data: data),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PettyCashPalette {
  const _PettyCashPalette({
    required this.scaffold,
    required this.background,
    required this.text,
    required this.muted,
    required this.surface,
    required this.border,
    required this.divider,
    required this.headerButton,
    required this.headerButtonBorder,
    required this.link,
    required this.expense,
    required this.expenseFill,
    required this.income,
    required this.incomeFill,
  });

  factory _PettyCashPalette.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  static const _dark = _PettyCashPalette(
    scaffold: AppColors.darkBackground,
    background: PettyCashTheme.background,
    text: PettyCashTheme.white,
    muted: PettyCashTheme.muted,
    surface: PettyCashTheme.surface,
    border: PettyCashTheme.border,
    divider: PettyCashTheme.divider,
    headerButton: PettyCashTheme.surface,
    headerButtonBorder: PettyCashTheme.border,
    link: PettyCashTheme.link,
    expense: PettyCashTheme.expense,
    expenseFill: PettyCashTheme.expenseFill,
    income: PettyCashTheme.income,
    incomeFill: PettyCashTheme.incomeFill,
  );

  static const _light = _PettyCashPalette(
    scaffold: AppColors.lightBackground,
    background: PettyCashTheme.lightBackground,
    text: PettyCashTheme.lightText,
    muted: PettyCashTheme.lightMuted,
    surface: PettyCashTheme.lightCard,
    border: PettyCashTheme.lightCardBorder,
    divider: PettyCashTheme.lightDivider,
    headerButton: PettyCashTheme.lightHeaderButton,
    headerButtonBorder: PettyCashTheme.lightHeaderButton,
    link: PettyCashTheme.lightLink,
    expense: PettyCashTheme.lightExpense,
    expenseFill: PettyCashTheme.lightExpenseFill,
    income: PettyCashTheme.lightIncome,
    incomeFill: PettyCashTheme.lightIncomeFill,
  );

  final Color headerButton;
  final Color headerButtonBorder;
  final Color link;
  final Color expense;
  final Color expenseFill;
  final Color income;
  final Color incomeFill;
  final Color scaffold;
  final Gradient background;
  final Color text;
  final Color muted;
  final Color surface;
  final Color border;
  final Color divider;
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final palette = _PettyCashPalette.of(context);
    return Row(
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
            'Petty Cash',
            textAlign: TextAlign.center,
            style: PettyCashTheme.title.copyWith(color: palette.text),
          ),
        ),
        const SizedBox(width: 36),
      ],
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.data});
  final PettyCashState data;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  static const _previewCount = 5;
  bool _showAll = false;

  void _openUsageForm() {
    final funds = widget.data.recordableFunds;
    if (funds.isEmpty) {
      showAppSnackBar(
        context,
        'Belum ada dana kas kecil aktif untuk Anda.',
        type: AppSnackType.info,
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: _PettyCashPalette.of(context).surface,
      builder: (_) => _UsageForm(funds: funds, allowTopUp: widget.data.isAdmin),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final palette = _PettyCashPalette.of(context);
    final controller = ref.read(pettyCashProvider.notifier);
    final summary = data.summary;
    final allItems = data.items;
    final items = _showAll ? allItems : allItems.take(_previewCount).toList();
    final canExpand = allItems.length > _previewCount || data.hasMore;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: [
          _BalanceCard(summary: summary),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PettyCashTheme.primary,
                foregroundColor: PettyCashTheme.white,
                shape: const StadiumBorder(),
              ),
              onPressed: _openUsageForm,
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Catat Keluar', style: PettyCashTheme.button),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Transaksi Terakhir',
                  style: PettyCashTheme.section.copyWith(color: palette.text),
                ),
              ),
              if (canExpand)
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  onTap: () {
                    setState(() => _showAll = !_showAll);
                    if (_showAll && data.hasMore) controller.loadMore();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: Text(
                      _showAll ? 'Lebih sedikit' : 'Lihat semua',
                      style: PettyCashTheme.linkText.copyWith(
                        color: palette.link,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (items.isEmpty)
            _EmptyCard(palette: palette)
          else
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: PettyCashTheme.cardRadius,
                border: Border.all(color: palette.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: AppSpacing.md,
                        endIndent: AppSpacing.md,
                        color: palette.divider,
                      ),
                    _TransactionRow(item: items[i]),
                  ],
                ],
              ),
            ),
          if (_showAll && data.hasMore)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: TextButton(
                onPressed: controller.loadMore,
                child: const Text('Muat lainnya'),
              ),
            ),
        ],
      ),
    );
  }
}

class _UsageForm extends ConsumerStatefulWidget {
  const _UsageForm({required this.funds, required this.allowTopUp});

  final List<PettyCashFund> funds;
  final bool allowTopUp;

  @override
  ConsumerState<_UsageForm> createState() => _UsageFormState();
}

class _UsageFormState extends ConsumerState<_UsageForm> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late PettyCashFund _fund = widget.funds.first;
  PettyCashTxType _type = PettyCashTxType.expense;
  DateTime _date = DateTime.now();
  final List<String> _receipts = [];
  bool _submitting = false;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickReceipts() async {
    final remaining = PettyCashUsageRequest.maxReceipts - _receipts.length;
    if (remaining <= 0) return;
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    final paths = picked
        .map((file) => file.path)
        .whereType<String>()
        .take(remaining)
        .toList();
    if (paths.isNotEmpty) setState(() => _receipts.addAll(paths));
  }

  Future<void> _submit() async {
    final amount = num.tryParse(_amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
    setState(() => _submitting = true);
    final result = await ref
        .read(pettyCashProvider.notifier)
        .addUsage(
          PettyCashUsageRequest(
            fundId: _fund.id,
            type: _type,
            amount: amount ?? 0,
            description: _description.text.trim(),
            usageDate: _date,
            receiptPaths: List.of(_receipts),
          ),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (result.ok) Navigator.of(context).pop();
    showAppSnackBar(
      context,
      result.message,
      type: result.ok ? AppSnackType.success : AppSnackType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _PettyCashPalette.of(context);
    final types = [
      PettyCashTxType.expense,
      PettyCashTxType.returned,
      if (widget.allowTopUp) PettyCashTxType.topUp,
    ];
    final accent = _typeColor(_type, palette);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: PettyCashTheme.iconRadius,
          borderSide: BorderSide(color: color, width: width),
        );
    InputDecoration field(String hint, IconData icon) => InputDecoration(
      hintText: hint,
      hintStyle: PettyCashTheme.rowCaption.copyWith(color: palette.muted),
      prefixIcon: Icon(icon, color: palette.muted, size: 20),
      filled: true,
      fillColor: palette.headerButton,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.compact,
      ),
      enabledBorder: border(palette.border),
      disabledBorder: border(palette.border),
      focusedBorder: border(PettyCashTheme.primary, 1.5),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Catat Transaksi Kas',
              style: PettyCashTheme.title.copyWith(
                color: palette.text,
                fontSize: AppFontSize.heading,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Pilih dana, jenis transaksi, lalu isi nominalnya.',
              style: PettyCashTheme.rowCaption.copyWith(color: palette.muted),
            ),
            const SizedBox(height: AppSpacing.lg),
            _FormLabel('Sumber Dana', palette: palette),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 108,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.funds.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (_, index) {
                  final fund = widget.funds[index];
                  return _FundChoice(
                    fund: fund,
                    selected: fund.id == _fund.id,
                    palette: palette,
                    onTap: _submitting
                        ? null
                        : () => setState(() => _fund = fund),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _FormLabel('Jenis Transaksi', palette: palette),
            const SizedBox(height: AppSpacing.sm),
            Row(
              spacing: AppSpacing.sm,
              children: [
                for (final type in types)
                  Expanded(
                    child: _TypeChoice(
                      type: type,
                      selected: type == _type,
                      color: _typeColor(type, palette),
                      palette: palette,
                      onTap: _submitting
                          ? null
                          : () => setState(() => _type = type),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _FormLabel('Nominal', palette: palette),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _amount,
              enabled: !_submitting,
              keyboardType: TextInputType.number,
              inputFormatters: [_ThousandsFormatter()],
              style: PettyCashTheme.balanceValue.copyWith(
                color: accent,
                fontSize: AppFontSize.display,
              ),
              decoration: field('0', Icons.payments_outlined).copyWith(
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.md,
                    right: AppSpacing.sm,
                  ),
                  child: Text(
                    'Rp',
                    style: PettyCashTheme.section.copyWith(
                      color: palette.muted,
                    ),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(),
                hintStyle: PettyCashTheme.balanceValue.copyWith(
                  color: palette.muted.withValues(alpha: 0.5),
                  fontSize: AppFontSize.display,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _FormLabel('Keterangan', palette: palette),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _description,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.sentences,
              style: PettyCashTheme.rowTitle.copyWith(
                color: palette.text,
                fontWeight: FontWeight.w500,
              ),
              decoration: field('Contoh: Makan siang tim', Icons.notes_rounded),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: _ActionTile(
                    icon: Icons.calendar_month_rounded,
                    label: 'Tanggal',
                    value: DateFormat('d MMM yyyy', 'id_ID').format(_date),
                    palette: palette,
                    onTap: _submitting ? null : _pickDate,
                  ),
                ),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.attach_file_rounded,
                    label: 'Bukti',
                    value:
                        '${_receipts.length}/'
                        '${PettyCashUsageRequest.maxReceipts} file',
                    palette: palette,
                    onTap:
                        _submitting ||
                            _receipts.length >=
                                PettyCashUsageRequest.maxReceipts
                        ? null
                        : _pickReceipts,
                  ),
                ),
              ],
            ),
            if (_receipts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final path in _receipts)
                    InputChip(
                      avatar: Icon(
                        Icons.description_outlined,
                        size: 16,
                        color: palette.link,
                      ),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          path.split(RegExp(r'[\\/]')).last,
                          overflow: TextOverflow.ellipsis,
                          style: PettyCashTheme.rowCaption.copyWith(
                            color: palette.text,
                          ),
                        ),
                      ),
                      backgroundColor: palette.headerButton,
                      side: BorderSide(color: palette.border),
                      onDeleted: _submitting
                          ? null
                          : () => setState(() => _receipts.remove(path)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: PettyCashTheme.primary,
                  foregroundColor: PettyCashTheme.white,
                  shape: const StadiumBorder(),
                ),
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: PettyCashTheme.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _submitting ? 'Menyimpan...' : 'Simpan ${_type.label}',
                  style: PettyCashTheme.button,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _typeColor(PettyCashTxType type, _PettyCashPalette palette) =>
    switch (type) {
      PettyCashTxType.expense => palette.expense,
      PettyCashTxType.returned => palette.income,
      PettyCashTxType.topUp => palette.link,
    };

IconData _typeIcon(PettyCashTxType type) => switch (type) {
  PettyCashTxType.expense => Icons.north_east_rounded,
  PettyCashTxType.returned => Icons.south_west_rounded,
  PettyCashTxType.topUp => Icons.add_rounded,
};

/// Format angka ribuan (1.250.000) saat mengetik nominal.
class _ThousandsFormatter extends TextInputFormatter {
  static final _format = NumberFormat.decimalPattern('id_ID');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = _format.format(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.text, {required this.palette});

  final String text;
  final _PettyCashPalette palette;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: PettyCashTheme.rowCaption.copyWith(
      color: palette.muted,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
    ),
  );
}

class _FundChoice extends StatelessWidget {
  const _FundChoice({
    required this.fund,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final PettyCashFund fund;
  final bool selected;
  final _PettyCashPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final category = fund.category == '-' ? null : fund.category;
    return SizedBox(
      width: 180,
      child: Material(
        color: selected
            ? PettyCashTheme.primary.withValues(alpha: 0.16)
            : palette.headerButton,
        shape: RoundedRectangleBorder(
          borderRadius: PettyCashTheme.cardRadius,
          side: BorderSide(
            color: selected ? PettyCashTheme.primary : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.compact),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        fund.purpose,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PettyCashTheme.rowTitle.copyWith(
                          color: palette.text,
                        ),
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: selected ? PettyCashTheme.primary : palette.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [?category, fund.employeeName].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PettyCashTheme.rowCaption.copyWith(
                    color: palette.muted,
                  ),
                ),
                const Spacer(),
                Text(
                  'Sisa saldo',
                  style: PettyCashTheme.rowCaption.copyWith(
                    color: palette.muted,
                    fontSize: AppFontSize.caption,
                  ),
                ),
                Text(
                  AppFormatters.rupiah(fund.balance.toInt()),
                  style: PettyCashTheme.amount.copyWith(
                    color: fund.balance > 0 ? palette.income : palette.expense,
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

class _TypeChoice extends StatelessWidget {
  const _TypeChoice({
    required this.type,
    required this.selected,
    required this.color,
    required this.palette,
    required this.onTap,
  });

  final PettyCashTxType type;
  final bool selected;
  final Color color;
  final _PettyCashPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? color.withValues(alpha: 0.16) : palette.headerButton,
    shape: RoundedRectangleBorder(
      borderRadius: PettyCashTheme.iconRadius,
      side: BorderSide(
        color: selected ? color : palette.border,
        width: selected ? 1.5 : 1,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.compact),
        child: Column(
          children: [
            Icon(
              _typeIcon(type),
              size: 20,
              color: selected ? color : palette.muted,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              type.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PettyCashTheme.rowCaption.copyWith(
                color: selected ? color : palette.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final _PettyCashPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: palette.headerButton,
    shape: RoundedRectangleBorder(
      borderRadius: PettyCashTheme.iconRadius,
      side: BorderSide(color: palette.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.compact),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: PettyCashTheme.primary.withValues(alpha: 0.16),
                borderRadius: PettyCashTheme.iconRadius,
              ),
              child: Icon(icon, size: 18, color: palette.link),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: PettyCashTheme.rowCaption.copyWith(
                      color: palette.muted,
                      fontSize: AppFontSize.caption,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PettyCashTheme.rowTitle.copyWith(
                      color: palette.text,
                      fontSize: AppFontSize.body,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BalanceCard extends StatefulWidget {
  const _BalanceCard({required this.summary});
  final PettyCashSummary summary;

  @override
  State<_BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<_BalanceCard> {
  bool _hidden = false;

  String _money(num value) =>
      _hidden ? 'Rp ••••••' : AppFormatters.rupiah(value.toInt());

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      decoration: const BoxDecoration(
        gradient: PettyCashTheme.balanceGradient,
        borderRadius: PettyCashTheme.cardRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Saldo Kas', style: PettyCashTheme.balanceLabel),
              ),
              IconButton(
                tooltip: _hidden ? 'Tampilkan saldo' : 'Sembunyikan saldo',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _hidden = !_hidden),
                icon: Icon(
                  _hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: PettyCashTheme.white,
                  size: 20,
                ),
              ),
            ],
          ),
          Text(
            _money(summary.balance),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PettyCashTheme.balanceValue,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Terpakai ${_money(summary.expense)} dari '
            '${_money(summary.income)} kas masuk',
            style: PettyCashTheme.balanceMeta,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: summary.usedRatio,
              minHeight: 8,
              backgroundColor: PettyCashTheme.balanceTrack,
              valueColor: const AlwaysStoppedAnimation(PettyCashTheme.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.item});
  final PettyCashRecord item;

  static IconData _iconFor(PettyCashRecord item) {
    if (item.isIncome) return Icons.account_balance_wallet_outlined;
    final text = '${item.category ?? ''} ${item.purpose ?? ''}'.toLowerCase();
    if (text.contains('konsumsi') ||
        text.contains('makan') ||
        text.contains('minum')) {
      return Icons.local_cafe_outlined;
    }
    if (text.contains('kurir') ||
        text.contains('kirim') ||
        text.contains('paket')) {
      return Icons.inventory_2_outlined;
    }
    if (text.contains('bensin') ||
        text.contains('transport') ||
        text.contains('parkir') ||
        text.contains('tol')) {
      return Icons.directions_car_outlined;
    }
    return Icons.receipt_long_outlined;
  }

  static String _dateLabel(DateTime date) {
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final day = isToday
        ? 'Hari ini'
        : DateFormat('d MMM', 'id_ID').format(date);
    return '$day · ${DateFormat('HH:mm', 'id_ID').format(date)}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = _PettyCashPalette.of(context);
    final income = item.isIncome;
    final accent = income ? palette.income : palette.expense;
    final date = item.date;
    final amount = item.amount;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: income ? palette.incomeFill : palette.expenseFill,
              borderRadius: PettyCashTheme.iconRadius,
            ),
            child: Icon(_iconFor(item), color: accent, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.purpose ?? 'Transaksi kas kecil',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PettyCashTheme.rowTitle.copyWith(color: palette.text),
                ),
                const SizedBox(height: 2),
                Text(
                  date == null ? 'Tanggal belum tersedia' : _dateLabel(date),
                  style: PettyCashTheme.rowCaption.copyWith(
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            amount == null
                ? '-'
                : '${income ? '+' : '-'} '
                      '${AppFormatters.rupiah(amount.toInt())}',
            style: PettyCashTheme.amount.copyWith(color: accent),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.palette});
  final _PettyCashPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: PettyCashTheme.cardRadius,
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined, color: palette.muted, size: 32),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Belum ada transaksi kas kecil.',
            textAlign: TextAlign.center,
            style: PettyCashTheme.rowCaption.copyWith(color: palette.muted),
          ),
        ],
      ),
    );
  }
}
