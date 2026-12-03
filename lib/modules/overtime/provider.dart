import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/config/env.dart';
import '../../core/network/dio_client.dart';
import '../auth/provider.dart';
import '../face/model.dart';
import 'model.dart';
import 'service.dart';

final overtimeServiceProvider = Provider<OvertimeService>(
  (ref) => Env.useMock
      ? MockOvertimeService()
      : ApiOvertimeService(ref.watch(dioProvider)),
);

final overtimeProvider =
    AsyncNotifierProvider<OvertimeController, OvertimeState>(
      OvertimeController.new,
    );

/// Hasil aksi lembur untuk ditampilkan view sebagai snackbar.
typedef OvertimeActionResult = ({bool ok, String message});

/// Navigasi ke kamera verifikasi wajah, disediakan oleh view.
typedef FaceVerifier = Future<FaceVerifyResult?> Function(FaceFlowArgs args);

class OvertimeState {
  const OvertimeState({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
    this.query = '',
    this.status = '',
    this.currentUserId = '',
    this.isBusy = false,
  });
  final List<OvertimeRecord> items;
  final int page;
  final int total;
  final bool hasMore;
  final String query;

  /// Kode status backend untuk filter (kosong = semua).
  final String status;
  final String currentUserId;
  final bool isBusy;

  OvertimeState copyWith({
    List<OvertimeRecord>? items,
    int? page,
    int? total,
    bool? hasMore,
    String? query,
    String? status,
    bool? isBusy,
  }) => OvertimeState(
    items: items ?? this.items,
    page: page ?? this.page,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    query: query ?? this.query,
    status: status ?? this.status,
    currentUserId: currentUserId,
    isBusy: isBusy ?? this.isBusy,
  );
}

class OvertimeController extends AsyncNotifier<OvertimeState> {
  static const _limit = 10;

  @override
  Future<OvertimeState> build() => _fetch();

  Future<OvertimeState> _fetch({
    int page = 1,
    String query = '',
    String status = '',
  }) async {
    final result = await ref
        .read(overtimeServiceProvider)
        .list(page: page, limit: _limit, query: query, status: status);
    return OvertimeState(
      items: result.items,
      page: result.page,
      total: result.total,
      hasMore: result.hasMore,
      query: query,
      status: status,
      currentUserId: ref.read(authProvider).user?.id ?? '',
    );
  }

  Future<void> search(String query) async {
    final current = state.value;
    final status = current?.status ?? '';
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
        .read(overtimeServiceProvider)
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

  Future<OvertimeActionResult> request({
    required DateTime date,
    required String description,
  }) => _guard(
    'Pengajuan lembur berhasil dibuat.',
    () => ref
        .read(overtimeServiceProvider)
        .request(date: date, description: description.trim()),
  );

  Future<OvertimeActionResult> checkIn(
    OvertimeRecord item,
    FaceVerifier verifyFace,
  ) => _presenceAction(
    item: item,
    faceMode: 'check-in',
    verifyFace: verifyFace,
    success: 'Check in lembur berhasil.',
    send: (userId, presence) => ref
        .read(overtimeServiceProvider)
        .checkIn(overtimeId: item.id ?? '', userId: userId, presence: presence),
  );

  Future<OvertimeActionResult> checkOut(
    OvertimeRecord item,
    FaceVerifier verifyFace, {
    String? proofPath,
  }) => _presenceAction(
    item: item,
    faceMode: 'check-out',
    verifyFace: verifyFace,
    success: 'Check out lembur berhasil, menunggu persetujuan.',
    send: (userId, presence) => ref
        .read(overtimeServiceProvider)
        .checkOut(
          overtimeId: item.id ?? '',
          userId: userId,
          presence: presence,
          proofPath: proofPath,
        ),
  );

  Future<OvertimeActionResult> decide(
    OvertimeRecord item, {
    required bool approve,
    String? reason,
    String? payMethod,
  }) {
    if (!approve && (reason == null || reason.trim().isEmpty)) {
      return Future.value((
        ok: false,
        message: 'Alasan penolakan wajib diisi.',
      ));
    }
    return _guard(
      approve ? 'Lembur disetujui.' : 'Lembur ditolak.',
      () => ref
          .read(overtimeServiceProvider)
          .decide(
            id: item.id ?? '',
            approve: approve,
            reason: reason?.trim(),
            payMethod: payMethod,
          ),
    );
  }

  Future<OvertimeActionResult> delete(OvertimeRecord item) => _guard(
    'Pengajuan lembur dihapus.',
    () => ref.read(overtimeServiceProvider).delete(item.id ?? ''),
  );

  Future<OvertimeActionResult> _presenceAction({
    required OvertimeRecord item,
    required String faceMode,
    required FaceVerifier verifyFace,
    required String success,
    required Future<OvertimeRecord> Function(
      String userId,
      OvertimePresence presence,
    )
    send,
  }) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) {
      return (ok: false, message: 'Sesi berakhir. Silakan login ulang.');
    }
    final position = await _position();
    if (position.message case final message?) {
      return (ok: false, message: message);
    }
    final pos = position.value!;
    final face = await verifyFace(
      FaceFlowArgs(
        employeeId: userId,
        mode: FaceFlowMode.verify,
        latitude: pos.latitude,
        longitude: pos.longitude,
        verifyMode: faceMode,
      ),
    );
    final token = face?.verificationToken;
    if (face == null || !face.matched || token == null || token.isEmpty) {
      return (ok: false, message: 'Verifikasi wajah dibatalkan atau gagal.');
    }
    final presence = OvertimePresence(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracy: pos.accuracy,
      faceVerificationToken: token,
      faceCaptureBase64: face.faceCaptureBase64 ?? '',
    );
    return _guard(success, () => send(userId, presence));
  }

  Future<({Position? value, String? message})> _position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return (value: null, message: 'Layanan lokasi belum aktif.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return (value: null, message: 'Izin lokasi ditolak.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return (value: position, message: null);
    } on Exception {
      return (value: null, message: 'Lokasi gagal diperoleh. Coba lagi.');
    }
  }

  Future<OvertimeActionResult> _guard(
    String success,
    Future<Object?> Function() action,
  ) async {
    final current = state.value;
    if (current != null) state = AsyncData(current.copyWith(isBusy: true));
    try {
      await action();
      await refresh();
      return (ok: true, message: success);
    } on Exception catch (error) {
      final latest = state.value;
      if (latest != null) state = AsyncData(latest.copyWith(isBusy: false));
      return (
        ok: false,
        message: networkErrorMessage(
          error,
          fallback: 'Permintaan lembur gagal diproses.',
        ),
      );
    }
  }
}
