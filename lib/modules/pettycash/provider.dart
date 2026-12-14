import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/dio_client.dart';
import '../auth/provider.dart';
import 'model.dart';
import 'service.dart';

final pettyCashServiceProvider = Provider<PettyCashService>(
  (ref) => Env.useMock
      ? MockPettyCashService()
      : ApiPettyCashService(ref.watch(dioProvider)),
);

final pettyCashProvider =
    AsyncNotifierProvider<PettyCashController, PettyCashState>(
      PettyCashController.new,
    );

/// Hasil aksi untuk ditampilkan view sebagai snackbar.
typedef PettyCashActionResult = ({bool ok, String message});

class PettyCashState {
  const PettyCashState({
    required this.funds,
    required this.page,
    required this.total,
    required this.hasMore,
    this.query = '',
    this.status = '',
    this.currentUserId = '',
    this.isAdmin = false,
  });
  final List<PettyCashFund> funds;
  final int page;
  final int total;
  final bool hasMore;
  final String query;
  final String status;
  final String currentUserId;

  /// Admin/Superadmin boleh mencatat tambahan dana (TOP_UP).
  final bool isAdmin;

  List<PettyCashFund> get activeFunds =>
      funds.where((fund) => !fund.isVoid).toList();

  /// Dana yang boleh dicatat pemakaiannya oleh pengguna ini.
  ///
  /// Sama seperti web: semua dana aktif yang dikirim API bisa dipilih. API
  /// sudah membatasi dana per pengguna, jadi pencocokan `userId` di sisi
  /// aplikasi tidak lagi dipakai (field itu tidak selalu sama dengan id sesi
  /// sehingga dana lain ikut tersembunyi). Dana dengan saldo diurutkan dulu.
  List<PettyCashFund> get recordableFunds =>
      [...activeFunds]..sort((a, b) => b.balance.compareTo(a.balance));

  /// Seluruh transaksi (dana masuk + pemakaian), terbaru di atas.
  List<PettyCashRecord> get items {
    final rows = activeFunds.expand(PettyCashRecord.fromFund).toList()
      ..sort(
        (a, b) =>
            (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)),
      );
    return rows;
  }

  PettyCashSummary get summary => PettyCashSummary.fromFunds(funds);

  PettyCashState copyWith({
    List<PettyCashFund>? funds,
    int? page,
    int? total,
    bool? hasMore,
    String? query,
    String? status,
  }) => PettyCashState(
    funds: funds ?? this.funds,
    page: page ?? this.page,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    query: query ?? this.query,
    status: status ?? this.status,
    currentUserId: currentUserId,
    isAdmin: isAdmin,
  );
}

class PettyCashController extends AsyncNotifier<PettyCashState> {
  static const _limit = 10;

  @override
  Future<PettyCashState> build() => _fetch();

  Future<PettyCashState> _fetch({
    int page = 1,
    String query = '',
    String status = '',
  }) async {
    final result = await ref
        .read(pettyCashServiceProvider)
        .list(page: page, limit: _limit, query: query, status: status);
    final user = ref.read(authProvider).user;
    final role = (user?.role ?? '').toLowerCase().replaceAll(' ', '');
    return PettyCashState(
      funds: result.funds,
      page: result.page,
      total: result.total,
      hasMore: result.hasMore,
      query: query,
      status: status,
      currentUserId: user?.id ?? '',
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
        .read(pettyCashServiceProvider)
        .list(
          page: current.page + 1,
          limit: _limit,
          query: current.query,
          status: current.status,
        );
    state = AsyncData(
      current.copyWith(
        funds: [...current.funds, ...result.funds],
        page: result.page,
        total: result.total,
        hasMore: result.hasMore,
      ),
    );
  }

  Future<PettyCashActionResult> addUsage(PettyCashUsageRequest request) async {
    if (request.description.trim().isEmpty) {
      return (ok: false, message: 'Keterangan wajib diisi.');
    }
    if (request.amount <= 0) {
      return (ok: false, message: 'Nominal harus lebih dari nol.');
    }
    final fund = state.value?.funds
        .where((item) => item.id == request.fundId)
        .firstOrNull;
    if (request.type == PettyCashTxType.returned &&
        fund != null &&
        request.amount > fund.balance) {
      return (ok: false, message: 'Nominal pengembalian melebihi sisa saldo.');
    }
    try {
      await ref.read(pettyCashServiceProvider).addUsage(request);
      await refresh();
      return (ok: true, message: '${request.type.label} berhasil dicatat.');
    } on Exception catch (error) {
      return (
        ok: false,
        message: networkErrorMessage(
          error,
          fallback: 'Transaksi kas kecil gagal dicatat.',
        ),
      );
    }
  }
}
