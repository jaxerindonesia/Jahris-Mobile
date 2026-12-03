import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/list_states.dart';
import '../../core/widgets/module_scaffold.dart';
import '../../core/widgets/status_chip.dart';
import 'model.dart';
import 'provider.dart';

class PerformanceView extends ConsumerWidget {
  const PerformanceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(performanceProvider);
    final isAdmin = value.value?.isAdmin ?? false;
    return ModuleScaffold(
      title: 'Performa',
      subtitle: 'Ringkasan penilaian karyawan.',
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => const _CreateForm(),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nilai Karyawan'),
            )
          : null,
      body: value.when(
        loading: () => const ListLoading(),
        error: (error, _) => ListError(
          message: networkErrorMessage(
            error,
            fallback: 'Data performa gagal dimuat.',
          ),
          onRetry: () => ref.invalidate(performanceProvider),
        ),
        data: (data) => _Content(data: data),
      ),
    );
  }
}

Color _ratingColor(PerformanceRating rating) => switch (rating) {
  PerformanceRating.excellent || PerformanceRating.good => AppColors.success,
  PerformanceRating.fair => AppColors.warning,
  PerformanceRating.poor => AppColors.danger,
};

String _periodLabel(String? period) {
  final parsed = DateTime.tryParse('${period ?? ''}-01');
  return parsed == null
      ? period ?? 'Periode belum tersedia'
      : DateFormat('MMMM yyyy', 'id_ID').format(parsed);
}

class _Content extends ConsumerWidget {
  const _Content({required this.data});
  final PerformanceState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(performanceProvider.notifier);
    final filter = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (code, label) in [
            ('', 'Semua'),
            for (final rating in PerformanceRating.values)
              (rating.code, rating.label),
          ])
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                label: Text(label),
                selected: data.status == code,
                onSelected: (_) => controller.filter(code),
              ),
            ),
        ],
      ),
    );
    if (data.items.isEmpty) {
      return Column(
        children: [
          filter,
          Expanded(
            child: ListEmpty(
              message: 'Belum ada data performa.',
              onRefresh: controller.refresh,
            ),
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: AppSpacing.navClearance),
        itemCount: data.items.length + 1 + (data.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (index == 0) return filter;
          final itemIndex = index - 1;
          if (itemIndex == data.items.length) {
            return TextButton(
              onPressed: controller.loadMore,
              child: const Text('Muat lainnya'),
            );
          }
          final item = data.items[itemIndex];
          return _Card(
            item: item,
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              showDragHandle: true,
              builder: (_) => _DetailSheet(item: item, isAdmin: data.isAdmin),
            ),
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.item, required this.onTap});
  final PerformanceRecord item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final score = item.score ?? 0;
    final scoreColor = _ratingColor(item.rating);
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: scoreColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadius.card),
                    bottomLeft: Radius.circular(AppRadius.card),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: scoreColor.withValues(alpha: 0.15),
                        child: Text(
                          _initials(item.employeeName ?? 'Karyawan'),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scoreColor,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.employeeName ?? 'Karyawan',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            Text(
                              _periodLabel(item.period),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            score.toStringAsFixed(1),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(color: scoreColor),
                          ),
                          StatusChip(label: item.status, color: scoreColor),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    final words = name.trim().split(' ').where((w) => w.isNotEmpty);
    return words.take(2).map((w) => w.characters.first).join();
  }
}

class _DetailSheet extends ConsumerWidget {
  const _DetailSheet({required this.item, required this.isAdmin});
  final PerformanceRecord item;
  final bool isAdmin;

  static const _kpiLabels = {
    'presentCount': 'Hadir',
    'lateCount': 'Terlambat',
    'absentCount': 'Alpha',
    'approvedSubmissionCount': 'Izin/Cuti disetujui',
    'completedTaskCount': 'Tugas selesai',
    'overdueTaskCount': 'Tugas terlambat',
    'collaborativeTaskCount': 'Tugas kolaborasi',
    'approvedOvertimeCount': 'Lembur disetujui',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(performanceDetailProvider(item.id ?? ''));
    final record = detail.value ?? item;
    final textTheme = Theme.of(context).textTheme;
    Widget scoreRow(String label, num? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          SizedBox(
            width: 120,
            child: LinearProgressIndicator(
              value: ((value ?? 0) / 5).clamp(0, 1).toDouble(),
              minHeight: 6,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text('${value ?? '-'}', style: textTheme.labelMedium),
        ],
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(record.employeeName ?? 'Karyawan', style: textTheme.titleMedium),
          Text(
            '${_periodLabel(record.period)} · '
            'Skor ${(record.score ?? 0).toStringAsFixed(1)} '
            '(${record.rating.label})',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          scoreRow('Produktivitas', record.productivity),
          scoreRow('Kualitas', record.quality),
          scoreRow('Kerja sama', record.teamwork),
          scoreRow('Disiplin', record.discipline),
          const SizedBox(height: AppSpacing.md),
          if (detail.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (detail.hasError)
            Text(
              'Rincian KPI gagal dimuat.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.danger),
            )
          else if (record.kpi.isNotEmpty) ...[
            Text('Rincian KPI', style: textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final entry in _kpiLabels.entries)
                  if (record.kpi[entry.key] != null)
                    Chip(
                      label: Text('${entry.value}: ${record.kpi[entry.key]}'),
                    ),
              ],
            ),
          ],
          if (record.notes case final notes? when notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Catatan', style: textTheme.labelLarge),
            Text(notes),
          ],
          if (record.evaluatedBy case final evaluator?) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Dinilai oleh $evaluator'
              '${record.evaluatedAt == null ? '' : ' · ${DateFormat('d MMM yyyy', 'id_ID').format(record.evaluatedAt!)}'}',
              style: textTheme.bodySmall,
            ),
          ],
          if (isAdmin) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () async {
                final result = await ref
                    .read(performanceProvider.notifier)
                    .delete(item);
                if (!context.mounted) return;
                if (result.ok) Navigator.of(context).pop();
                showAppSnackBar(
                  context,
                  result.message,
                  type: result.ok ? AppSnackType.success : AppSnackType.error,
                );
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Hapus Penilaian'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CreateForm extends ConsumerStatefulWidget {
  const _CreateForm();

  @override
  ConsumerState<_CreateForm> createState() => _CreateFormState();
}

class _CreateFormState extends ConsumerState<_CreateForm> {
  final _notes = TextEditingController();
  String? _userId;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month - 1);
  bool _submitting = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Pilih bulan periode',
    );
    if (picked != null) {
      setState(() => _month = DateTime(picked.year, picked.month));
    }
  }

  Future<void> _submit() async {
    final userId = _userId;
    if (userId == null) {
      showAppSnackBar(
        context,
        'Pilih karyawan terlebih dahulu.',
        type: AppSnackType.error,
      );
      return;
    }
    setState(() => _submitting = true);
    final result = await ref
        .read(performanceProvider.notifier)
        .create(userId: userId, month: _month, notes: _notes.text);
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
    final employees = ref.watch(performanceEmployeeOptionsProvider);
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
            'Nilai Kinerja Karyawan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Skor KPI dihitung otomatis dari kehadiran, tugas, pengajuan, '
            'dan lembur pada periode tersebut.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          employees.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              networkErrorMessage(
                error,
                fallback: 'Daftar karyawan gagal dimuat.',
              ),
            ),
            data: (items) => DropdownButtonFormField<String>(
              initialValue: _userId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Karyawan'),
              items: [
                for (final item in items)
                  DropdownMenuItem(value: item.id, child: Text(item.name)),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() => _userId = value),
            ),
          ),
          const SizedBox(height: AppSpacing.compact),
          OutlinedButton.icon(
            onPressed: _submitting ? null : _pickMonth,
            icon: const Icon(Icons.calendar_month_rounded, size: 18),
            label: Text(
              'Periode ${DateFormat('MMMM yyyy', 'id_ID').format(_month)}',
            ),
          ),
          const SizedBox(height: AppSpacing.compact),
          TextField(
            controller: _notes,
            enabled: !_submitting,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan Penilaian'),
          ),
        ],
      ),
    );
  }
}
