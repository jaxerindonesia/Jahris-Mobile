import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/config/env.dart';
import '../../core/network/dio_client.dart';
import '../auth/provider.dart';
import '../employee/provider.dart';
import 'model.dart';
import 'service.dart';

final performanceServiceProvider = Provider<PerformanceService>(
  (ref) => Env.useMock
      ? MockPerformanceService()
      : ApiPerformanceService(ref.watch(dioProvider)),
);

final performanceProvider =
    AsyncNotifierProvider<PerformanceController, PerformanceState>(
      PerformanceController.new,
    );

/// Detail penilaian beserta `kpiBreakdown`.
final performanceDetailProvider =
    FutureProvider.family<PerformanceRecord, String>(
      (ref, id) => ref.read(performanceServiceProvider).detail(id),
    );

/// Daftar karyawan untuk form penilaian (admin saja).
final performanceEmployeeOptionsProvider =
    FutureProvider<List<PerformanceEmployeeOption>>((ref) async {
      final page = await ref
          .read(employeeServiceProvider)
          .list(limit: 200, status: 'active');
      return [
        for (final employee in page.items)
          PerformanceEmployeeOption(id: employee.id, name: employee.name),
      ];
    });

typedef PerformanceActionResult = ({bool ok, String message});

class PerformanceState {
  const PerformanceState({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
    this.query = '',
    this.status = '',
    this.isAdmin = false,
  });
  final List<PerformanceRecord> items;
  final int page;
  final int total;
  final bool hasMore;
  final String query;

  /// Kode [PerformanceRating] untuk filter (kosong = semua).
  final String status;
  final bool isAdmin;

  PerformanceState copyWith({
    List<PerformanceRecord>? items,
    int? page,
    int? total,
    bool? hasMore,
    String? query,
    String? status,
  }) => PerformanceState(
    items: items ?? this.items,
    page: page ?? this.page,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    query: query ?? this.query,
    status: status ?? this.status,
    isAdmin: isAdmin,
  );
}

class PerformanceController extends AsyncNotifier<PerformanceState> {
  static const _limit = 10;

  @override
  Future<PerformanceState> build() => _fetch();

  Future<PerformanceState> _fetch({
    int page = 1,
    String query = '',
    String status = '',
  }) async {
    final result = await ref
        .read(performanceServiceProvider)
        .list(page: page, limit: _limit, query: query, status: status);
    final role = (ref.read(authProvider).user?.role ?? '')
        .toLowerCase()
        .replaceAll(' ', '');
    return PerformanceState(
      items: result.items,
      page: result.page,
      total: result.total,
      hasMore: result.hasMore,
      query: query,
      status: status,
      isAdmin: role == 'admin' || role == 'superadmin',
    );
  }

  Future<void> search(String query) async {
    final status = state.value?.status ?? '';
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _fetch(query: query.trim(), status: status),
    );
  }

  Future<void> filter(String status) async {
    final query = state.value?.query ?? '';
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetch(query: query, status: status));
  }

  Future<void> refresh() async {
    final current = state.value;
    state = await AsyncValue.guard(
      () => _fetch(query: current?.query ?? '', status: current?.status ?? ''),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore) return;
    final result = await ref
        .read(performanceServiceProvider)
        .list(
          page: current.page + 1,
          limit: _limit,
          query: current.query,
          status: current.status,
        );
    state = AsyncData(
      current.copyWith(
        items: [...current.items, ...result.items],
        page: result.page,
        total: result.total,
        hasMore: result.hasMore,
      ),
    );
  }

  Future<PerformanceActionResult> create({
    required String userId,
    required DateTime month,
    String? notes,
  }) async {
    final evaluator = ref.read(authProvider).user?.name ?? 'Admin';
    try {
      await ref
          .read(performanceServiceProvider)
          .create(
            userId: userId,
            period: DateFormat('yyyy-MM').format(month),
            evaluatedBy: evaluator,
            notes: notes?.trim(),
          );
      await refresh();
      return (ok: true, message: 'Penilaian kinerja berhasil dibuat.');
    } on Exception catch (error) {
      return (
        ok: false,
        message: networkErrorMessage(
          error,
          fallback: 'Penilaian kinerja gagal dibuat.',
        ),
      );
    }
  }

  Future<PerformanceActionResult> delete(PerformanceRecord item) async {
    try {
      await ref.read(performanceServiceProvider).delete(item.id ?? '');
      await refresh();
      return (ok: true, message: 'Penilaian dihapus.');
    } on Exception catch (error) {
      return (
        ok: false,
        message: networkErrorMessage(
          error,
          fallback: 'Penilaian gagal dihapus.',
        ),
      );
    }
  }
}
