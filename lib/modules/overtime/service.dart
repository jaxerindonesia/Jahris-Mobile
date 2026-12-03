import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_endpoints.dart';
import '../../core/network/api_response.dart';
import 'model.dart';

abstract interface class OvertimeService {
  Future<OvertimePage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  });

  /// POST /overtimes/request → lembur berstatus DRAFT.
  Future<OvertimeRecord> request({
    required DateTime date,
    required String description,
  });

  /// POST /overtimes/check-in (JSON, wajah mode `check-in`).
  Future<OvertimeRecord> checkIn({
    required String overtimeId,
    required String userId,
    required OvertimePresence presence,
  });

  /// POST /overtimes/check-out (multipart, wajah mode `check-out`).
  Future<OvertimeRecord> checkOut({
    required String overtimeId,
    required String userId,
    required OvertimePresence presence,
    String? proofPath,
  });

  /// PUT /overtimes/:id dengan `approvalAction` APPROVE/REJECT.
  /// [payMethod] (`PER_HOUR`/`PER_DAY`) wajib pada persetujuan terakhir.
  Future<void> decide({
    required String id,
    required bool approve,
    String? reason,
    String? payMethod,
  });

  Future<void> delete(String id);
}

class ApiOvertimeService implements OvertimeService {
  const ApiOvertimeService(this._dio);
  final Dio _dio;

  @override
  Future<OvertimePage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  }) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.overtimes,
      queryParameters: {
        'page': page,
        'limit': limit,
        if (query != null && query.isNotEmpty) 'search': query,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final rows = apiList(response.data, collectionKeys: const ['overtimes']);
    final meta = apiPageMeta(
      response.data,
      fallbackPage: page,
      itemCount: rows.length,
      limit: limit,
    );
    return OvertimePage(
      items: rows.map(OvertimeRecord.fromJson).toList(),
      page: meta.page,
      total: meta.total,
      hasMore: meta.hasMore,
    );
  }

  @override
  Future<OvertimeRecord> request({
    required DateTime date,
    required String description,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.overtimeRequest,
      data: {
        'overtimeDate': DateFormat('yyyy-MM-dd').format(date),
        'description': description,
      },
    );
    return OvertimeRecord.fromJson(apiObject(response.data));
  }

  @override
  Future<OvertimeRecord> checkIn({
    required String overtimeId,
    required String userId,
    required OvertimePresence presence,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.overtimeCheckIn,
      data: {
        'overtimeId': overtimeId,
        'userId': userId,
        'checkInLocation': presence.locationJson(),
        'faceCaptureBase64': presence.faceCaptureBase64,
        'faceVerificationToken': presence.faceVerificationToken,
      },
    );
    return OvertimeRecord.fromJson(apiObject(response.data));
  }

  @override
  Future<OvertimeRecord> checkOut({
    required String overtimeId,
    required String userId,
    required OvertimePresence presence,
    String? proofPath,
  }) async {
    final form = FormData.fromMap({
      'overtimeId': overtimeId,
      'userId': userId,
      'checkOutLocation': jsonEncode(presence.locationJson()),
      'faceCaptureBase64': presence.faceCaptureBase64,
      'faceVerificationToken': presence.faceVerificationToken,
      if (proofPath != null && proofPath.isNotEmpty)
        'file': await MultipartFile.fromFile(proofPath),
    });
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.overtimeCheckOut,
      data: form,
    );
    return OvertimeRecord.fromJson(apiObject(response.data));
  }

  @override
  Future<void> decide({
    required String id,
    required bool approve,
    String? reason,
    String? payMethod,
  }) => _dio.put<void>(
    ApiEndpoints.overtime(id),
    data: {
      'approvalAction': approve ? 'APPROVE' : 'REJECT',
      if (!approve) 'rejectionReason': reason ?? '',
      if (approve && payMethod != null) 'payMethod': payMethod,
    },
  );

  @override
  Future<void> delete(String id) =>
      _dio.delete<void>(ApiEndpoints.overtime(id));
}

class MockOvertimeService implements OvertimeService {
  MockOvertimeService();

  static const _me = 'mock-employee-1';

  final List<OvertimeRecord> _items = [
    OvertimeRecord(
      id: 'ot-1',
      userId: _me,
      employeeName: 'Kamu',
      date: DateTime(2026, 10, 30),
      hours: 3.5,
      status: 'PENDING',
      startAt: DateTime(2026, 10, 30, 18),
      endAt: DateTime(2026, 10, 30, 20, 30),
      note: 'Deploy rilis Jahris v1.0',
      estimatedPay: 262500,
    ),
    OvertimeRecord(
      id: 'ot-2',
      userId: _me,
      employeeName: 'Kamu',
      date: DateTime(2026, 10, 21),
      hours: 2,
      status: 'APPROVED',
      startAt: DateTime(2026, 10, 21, 17, 30),
      endAt: DateTime(2026, 10, 21, 19, 30),
      note: 'Persiapan demo klien',
      estimatedPay: 150000,
    ),
    OvertimeRecord(
      id: 'ot-3',
      userId: _me,
      employeeName: 'Kamu',
      date: DateTime(2026, 10, 2),
      hours: 1,
      status: 'REJECTED',
      startAt: DateTime(2026, 10, 2, 18),
      endAt: DateTime(2026, 10, 2, 19),
      note: 'Rapat evaluasi Q3',
      estimatedPay: 75000,
    ),
  ];

  @override
  Future<OvertimePage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final filtered = _items.where((item) {
      final matchesQuery =
          query == null ||
          (item.employeeName ?? '').toLowerCase().contains(query.toLowerCase());
      final matchesStatus =
          status == null || status.isEmpty || item.status == status;
      return matchesQuery && matchesStatus;
    }).toList();
    return OvertimePage(
      items: filtered,
      page: page,
      total: filtered.length,
      hasMore: false,
    );
  }

  @override
  Future<OvertimeRecord> request({
    required DateTime date,
    required String description,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final record = OvertimeRecord(
      id: 'ot-${_items.length + 1}',
      userId: _me,
      employeeName: 'Kamu',
      date: date,
      status: 'DRAFT',
      note: description,
    );
    _items.insert(0, record);
    return record;
  }

  OvertimeRecord _replace(
    String id,
    OvertimeRecord Function(OvertimeRecord) f,
  ) {
    final index = _items.indexWhere((item) => item.id == id);
    final updated = f(_items[index]);
    _items[index] = updated;
    return updated;
  }

  @override
  Future<OvertimeRecord> checkIn({
    required String overtimeId,
    required String userId,
    required OvertimePresence presence,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _replace(
      overtimeId,
      (item) => OvertimeRecord(
        id: item.id,
        userId: item.userId,
        employeeName: item.employeeName,
        date: item.date,
        status: 'CHECKED_IN',
        startAt: DateTime.now(),
        note: item.note,
      ),
    );
  }

  @override
  Future<OvertimeRecord> checkOut({
    required String overtimeId,
    required String userId,
    required OvertimePresence presence,
    String? proofPath,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final now = DateTime.now();
    return _replace(
      overtimeId,
      (item) => OvertimeRecord(
        id: item.id,
        userId: item.userId,
        employeeName: item.employeeName,
        date: item.date,
        status: 'PENDING',
        startAt: item.startAt,
        endAt: now,
        hours: item.startAt == null
            ? 0
            : now.difference(item.startAt!).inMinutes / 60,
        note: item.note,
      ),
    );
  }

  @override
  Future<void> decide({
    required String id,
    required bool approve,
    String? reason,
    String? payMethod,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Future<void> delete(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _items.removeWhere((item) => item.id == id);
  }
}
