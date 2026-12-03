import 'package:dio/dio.dart';

import '../../core/network/api_endpoints.dart';
import '../../core/network/api_response.dart';
import 'model.dart';

abstract interface class HolidayService {
  Future<List<Holiday>> list({required int year});
}

/// GET /holidays?year= dari backend JAHRIS (sumber yang sama dengan
/// perhitungan absensi di server).
class ApiHolidayService implements HolidayService {
  const ApiHolidayService(this._dio);

  final Dio _dio;

  @override
  Future<List<Holiday>> list({required int year}) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.holidays,
      queryParameters: {'year': year},
    );
    final holidays = apiList(response.data).map(Holiday.fromJson).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return holidays;
  }
}

class MockHolidayService implements HolidayService {
  const MockHolidayService();

  @override
  Future<List<Holiday>> list({required int year}) async {
    final holidays = [
      Holiday(
        name: 'Hari Raya Natal',
        date: DateTime(2026, 12, 25),
        type: HolidayType.national,
      ),
      Holiday(
        name: 'Cuti Bersama Natal',
        date: DateTime(2026, 12, 24),
        type: HolidayType.collectiveLeave,
      ),
      Holiday(
        name: 'Tahun Baru 2027',
        date: DateTime(2027, 1, 1),
        type: HolidayType.national,
      ),
      Holiday(
        name: 'Tahun Baru Imlek',
        date: DateTime(2027, 2, 6),
        type: HolidayType.national,
      ),
    ];
    return holidays.where((holiday) => holiday.date.year == year).toList();
  }
}
