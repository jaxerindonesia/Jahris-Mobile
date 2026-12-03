/// Kategori skor sesuai filter `score` di GET /performances (skala 0–5).
enum PerformanceRating {
  excellent('excellent', 'Sangat Baik'),
  good('good', 'Baik'),
  fair('fair', 'Cukup'),
  poor('poor', 'Kurang');

  const PerformanceRating(this.code, this.label);

  final String code;
  final String label;

  static PerformanceRating fromScore(num score) {
    if (score >= 4.5) return excellent;
    if (score >= 3.5) return good;
    if (score >= 2.5) return fair;
    return poor;
  }
}

class PerformanceRecord {
  const PerformanceRecord({
    this.id,
    this.userId,
    this.employeeName,
    this.position,
    this.period,
    this.score,
    this.productivity,
    this.quality,
    this.teamwork,
    this.discipline,
    this.notes,
    this.evaluatedBy,
    this.evaluatedAt,
    this.kpi = const {},
  });

  final String? id;
  final String? userId;
  final String? employeeName;
  final String? position;

  /// Format `YYYY-MM`.
  final String? period;

  /// Skor total 0–5.
  final num? score;
  final num? productivity;
  final num? quality;
  final num? teamwork;
  final num? discipline;
  final String? notes;
  final String? evaluatedBy;
  final DateTime? evaluatedAt;

  /// `kpiBreakdown` dari GET /performances/:id (jumlah hadir, tugas, dll).
  final Map<String, dynamic> kpi;

  PerformanceRating get rating => PerformanceRating.fromScore(score ?? 0);

  /// Label status lama dipertahankan agar kompatibel dengan view.
  String get status => rating.label;

  factory PerformanceRecord.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'] ?? json['user'];
    final breakdown = json['kpiBreakdown'];
    return PerformanceRecord(
      id: _text(json['id'] ?? json['_id']),
      userId: _text(
        json['userId'] ??
            (employee is Map<String, dynamic> ? employee['id'] : null),
      ),
      employeeName: _text(
        json['employeeName'] ??
            (employee is Map<String, dynamic>
                ? employee['name'] ?? employee['fullName']
                : employee),
      ),
      position: employee is Map<String, dynamic>
          ? _text(employee['position'])
          : null,
      period: _text(json['period']),
      score: _number(json['totalScore'] ?? json['score']),
      productivity: _number(json['productivity']),
      quality: _number(json['quality']),
      teamwork: _number(json['teamwork']),
      discipline: _number(json['discipline']),
      notes: _text(json['notes']),
      evaluatedBy: _text(json['evaluatedBy']),
      evaluatedAt: json['evaluatedAt'] is String
          ? DateTime.tryParse(json['evaluatedAt'] as String)?.toLocal()
          : null,
      kpi: breakdown is Map<String, dynamic>
          ? Map.unmodifiable(breakdown)
          : const {},
    );
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (userId != null) 'userId': userId,
    if (employeeName != null) 'user': {'name': employeeName},
    if (period != null) 'period': period,
    if (score != null) 'totalScore': score,
    if (productivity != null) 'productivity': productivity,
    if (quality != null) 'quality': quality,
    if (teamwork != null) 'teamwork': teamwork,
    if (discipline != null) 'discipline': discipline,
    if (notes != null) 'notes': notes,
    if (evaluatedBy != null) 'evaluatedBy': evaluatedBy,
    if (evaluatedAt != null) 'evaluatedAt': evaluatedAt!.toIso8601String(),
    if (kpi.isNotEmpty) 'kpiBreakdown': kpi,
  };
}

class PerformancePage {
  const PerformancePage({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
  });
  final List<PerformanceRecord> items;
  final int page;
  final int total;
  final bool hasMore;
}

/// Opsi karyawan untuk form penilaian (admin).
class PerformanceEmployeeOption {
  const PerformanceEmployeeOption({required this.id, required this.name});
  final String id;
  final String name;
}

String? _text(dynamic value) => value?.toString();
num? _number(dynamic value) => value == null
    ? null
    : value is num
    ? value
    : num.tryParse('$value');
