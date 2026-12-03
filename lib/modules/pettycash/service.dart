import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_endpoints.dart';
import '../../core/network/api_response.dart';
import 'model.dart';

abstract interface class PettyCashService {
  Future<PettyCashPage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  });

  /// POST /pettycash/:id/usage (multipart, field bukti `files`).
  Future<void> addUsage(PettyCashUsageRequest request);
}

class ApiPettyCashService implements PettyCashService {
  const ApiPettyCashService(this._dio);
  final Dio _dio;

  @override
  Future<PettyCashPage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  }) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.pettyCash,
      queryParameters: {
        'page': page,
        'limit': limit,
        if (query != null && query.isNotEmpty) 'search': query,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final rows = apiList(response.data, collectionKeys: const ['pettycash']);
    final meta = apiPageMeta(
      response.data,
      fallbackPage: page,
      itemCount: rows.length,
      limit: limit,
    );
    return PettyCashPage(
      funds: rows.map(PettyCashFund.fromJson).toList(),
      page: meta.page,
      total: meta.total,
      hasMore: meta.hasMore,
    );
  }

  @override
  Future<void> addUsage(PettyCashUsageRequest request) async {
    final form = FormData.fromMap({
      'description': request.description,
      'amount': request.amount.toString(),
      'usageDate': DateFormat('yyyy-MM-dd').format(request.usageDate),
      'transactionType': request.type.code,
    });
    for (final path in request.receiptPaths.take(
      PettyCashUsageRequest.maxReceipts,
    )) {
      form.files.add(MapEntry('files', await MultipartFile.fromFile(path)));
    }
    await _dio.post<void>(
      ApiEndpoints.pettyCashUsage(request.fundId),
      data: form,
    );
  }
}

class MockPettyCashService implements PettyCashService {
  MockPettyCashService();

  final List<PettyCashFund> _funds = [
    PettyCashFund(
      id: 'pc-1',
      userId: 'mock-employee-1',
      employeeName: 'Nadia Putri',
      purpose: 'Operasional kantor',
      category: 'Operasional',
      amount: 1000000,
      status: 'PENDING',
      transferDate: DateTime.now().subtract(const Duration(days: 7)),
      usages: [
        PettyCashUsage(
          id: 'u-1',
          description: 'Konsumsi rapat mingguan',
          amount: 185000,
          type: PettyCashTxType.expense,
          usageDate: DateTime.now(),
        ),
        PettyCashUsage(
          id: 'u-2',
          description: 'Kurir dokumen',
          amount: 45000,
          type: PettyCashTxType.expense,
          usageDate: DateTime.now().subtract(const Duration(days: 2)),
        ),
      ],
    ),
  ];

  @override
  Future<PettyCashPage> list({
    int page = 1,
    int limit = 10,
    String? query,
    String? status,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return PettyCashPage(
      funds: List.of(_funds),
      page: 1,
      total: _funds.length,
      hasMore: false,
    );
  }

  @override
  Future<void> addUsage(PettyCashUsageRequest request) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final index = _funds.indexWhere((fund) => fund.id == request.fundId);
    if (index < 0) return;
    final fund = _funds[index];
    _funds[index] = PettyCashFund(
      id: fund.id,
      userId: fund.userId,
      employeeName: fund.employeeName,
      purpose: fund.purpose,
      category: fund.category,
      amount: fund.amount,
      status: fund.status,
      transferDate: fund.transferDate,
      usages: [
        ...fund.usages,
        PettyCashUsage(
          id: 'u-${fund.usages.length + 1}',
          description: request.description,
          amount: request.amount,
          type: request.type,
          usageDate: request.usageDate,
        ),
      ],
    );
  }
}
