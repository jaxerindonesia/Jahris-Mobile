import 'package:dio/dio.dart';

import '../../core/network/api_endpoints.dart';
import '../../core/network/api_response.dart';
import 'model.dart';

abstract interface class PerformanceService {
  /// [status] berisi kode rating (excellent/good/fair/poor) → query `score`.
  Future<PerformancePage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  });

  /// GET /performances/:id, termasuk `kpiBreakdown`.
  Future<PerformanceRecord> detail(String id);

  /// POST /performances — skor KPI dihitung otomatis oleh server.
  Future<void> create({
    required String userId,
    required String period,
    required String evaluatedBy,
    String? notes,
  });

  Future<void> delete(String id);
}

class ApiPerformanceService implements PerformanceService {
  const ApiPerformanceService(this._dio);
  final Dio _dio;

  @override
  Future<PerformancePage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  }) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.performances,
      queryParameters: {
        'page': page,
        'limit': limit,
        if (query != null && query.isNotEmpty) 'search': query,
        if (status != null && status.isNotEmpty) 'score': status,
      },
    );
    final rows = apiList(response.data, collectionKeys: const ['performances']);
    final meta = apiPageMeta(
      response.data,
      fallbackPage: page,
      itemCount: rows.length,
      limit: limit,
    );
    return PerformancePage(
      items: rows.map(PerformanceRecord.fromJson).toList(),
      page: meta.page,
      total: meta.total,
      hasMore: meta.hasMore,
    );
  }

  @override
  Future<PerformanceRecord> detail(String id) async {
    final response = await _dio.get<dynamic>(ApiEndpoints.performance(id));
    return PerformanceRecord.fromJson(apiObject(response.data));
  }

  @override
  Future<void> create({
    required String userId,
    required String period,
    required String evaluatedBy,
    String? notes,
  }) => _dio.post<void>(
    ApiEndpoints.performances,
    data: {
      'userId': userId,
      'period': period,
      'evaluatedBy': evaluatedBy,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    },
  );

  @override
  Future<void> delete(String id) =>
      _dio.delete<void>(ApiEndpoints.performance(id));
}

class MockPerformanceService implements PerformanceService {
  MockPerformanceService();

  final List<PerformanceRecord> _items = [
    PerformanceRecord(
      id: 'pf-1',
      userId: 'mock-employee-1',
      employeeName: 'Nadia Putri',
      period: '2026-10',
      score: 4.6,
      productivity: 5,
      quality: 4,
      teamwork: 5,
      discipline: 4,
      evaluatedBy: 'Admin',
      evaluatedAt: DateTime(2026, 11, 1),
      kpi: const {'presentCount': 21, 'lateCount': 1, 'completedTaskCount': 18},
    ),
    PerformanceRecord(
      id: 'pf-2',
      userId: 'mock-employee-2',
      employeeName: 'Rizky Pratama',
      period: '2026-10',
      score: 3.2,
      productivity: 3,
      quality: 3,
      teamwork: 4,
      discipline: 3,
      evaluatedBy: 'Admin',
      evaluatedAt: DateTime(2026, 11, 1),
    ),
  ];

  @override
  Future<PerformancePage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final filtered = _items
        .where(
          (item) => status == null || status.isEmpty
              ? true
              : item.rating.code == status,
        )
        .toList();
    return PerformancePage(
      items: filtered,
      page: 1,
      total: filtered.length,
      hasMore: false,
    );
  }

  @override
  Future<PerformanceRecord> detail(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return _items.firstWhere((item) => item.id == id);
  }

  @override
  Future<void> create({
    required String userId,
    required String period,
    required String evaluatedBy,
    String? notes,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _items.insert(
      0,
      PerformanceRecord(
        id: 'pf-${_items.length + 1}',
        userId: userId,
        employeeName: 'Karyawan',
        period: period,
        score: 4,
        notes: notes,
        evaluatedBy: evaluatedBy,
      ),
    );
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((item) => item.id == id);
  }
}
