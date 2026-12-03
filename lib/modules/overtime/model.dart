/// Status lembur dari backend: DRAFT → CHECKED_IN → PENDING → APPROVED/REJECTED.
enum OvertimeStatus {
  draft('DRAFT', 'Draft'),
  checkedIn('CHECKED_IN', 'Sedang Lembur'),
  pending('PENDING', 'Menunggu'),
  approved('APPROVED', 'Disetujui'),
  rejected('REJECTED', 'Ditolak'),
  unknown('', 'Belum diketahui');

  const OvertimeStatus(this.code, this.label);

  final String code;
  final String label;

  static OvertimeStatus parse(String? value) {
    final normalized = (value ?? '').trim().toUpperCase();
    for (final status in values) {
      if (status.code.isNotEmpty && status.code == normalized) return status;
    }
    final lower = normalized.toLowerCase();
    if (lower.contains('setuju')) return approved;
    if (lower.contains('tolak')) return rejected;
    if (lower.contains('tunggu')) return pending;
    return unknown;
  }
}

class OvertimeApproval {
  const OvertimeApproval({
    required this.approverUserId,
    required this.approverName,
    required this.status,
  });

  final String approverUserId;
  final String approverName;
  final OvertimeStatus status;

  factory OvertimeApproval.fromJson(Map<String, dynamic> json) {
    final approver = json['approverUser'];
    return OvertimeApproval(
      approverUserId: json['approverUserId']?.toString() ?? '',
      approverName: approver is Map<String, dynamic>
          ? approver['name']?.toString() ?? '-'
          : '-',
      status: OvertimeStatus.parse(json['status']?.toString()),
    );
  }

  Map<String, dynamic> toJson() => {
    'approverUserId': approverUserId,
    'approverUser': {'name': approverName},
    'status': status.code,
  };
}

class OvertimeRecord {
  const OvertimeRecord({
    this.id,
    this.userId,
    this.employeeName,
    this.date,
    this.hours,
    this.status,
    this.startAt,
    this.endAt,
    this.note,
    this.estimatedPay,
    this.rejectReason,
    this.approvals = const [],
  });

  final String? id;
  final String? userId;
  final String? employeeName;
  final DateTime? date;
  final double? hours;

  /// Kode status mentah dari backend (mis. `PENDING`).
  final String? status;
  final DateTime? startAt;
  final DateTime? endAt;
  final String? note;
  final double? estimatedPay;
  final String? rejectReason;
  final List<OvertimeApproval> approvals;

  OvertimeStatus get statusKind => OvertimeStatus.parse(status);
  String get statusLabel => statusKind.label;

  bool get _isToday {
    final value = date;
    if (value == null) return false;
    final local = value.toLocal();
    final now = DateTime.now();
    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }

  bool isOwnedBy(String currentUserId) => userId == currentUserId;

  /// Check in lembur hanya untuk draft milik sendiri pada tanggal pengajuan.
  bool canCheckIn(String currentUserId) =>
      isOwnedBy(currentUserId) &&
      statusKind == OvertimeStatus.draft &&
      _isToday;

  bool canCheckOut(String currentUserId) =>
      isOwnedBy(currentUserId) && statusKind == OvertimeStatus.checkedIn;

  /// Approver yang keputusannya masih menunggu.
  bool canDecide(String currentUserId) =>
      statusKind == OvertimeStatus.pending &&
      approvals.any(
        (item) =>
            item.approverUserId == currentUserId &&
            item.status == OvertimeStatus.pending,
      );

  // Terverifikasi dari GET /overtimes (Next.js hr-management).
  factory OvertimeRecord.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'] ?? json['user'];
    final decisions = json['approvalDecisions'];
    final minutes = json['overtimeMinutes'];
    return OvertimeRecord(
      id: _text(json['id'] ?? json['_id']),
      userId: _text(
        json['userId'] ??
            (employee is Map<String, dynamic> ? employee['id'] : null),
      ),
      employeeName: _text(
        json['employeeName'] ??
            json['employee_name'] ??
            (employee is Map<String, dynamic>
                ? employee['name'] ?? employee['fullName']
                : employee),
      ),
      date: _date(json['overtimeDate'] ?? json['date'] ?? json['createdAt']),
      hours: minutes is num && minutes > 0
          ? minutes.toDouble() / 60
          : _number(json['hours'] ?? json['duration'] ?? json['totalHours']),
      status: _text(json['status']),
      startAt: _date(
        json['startTime'] ?? json['startAt'] ?? json['start_time'],
      ),
      endAt: _date(json['endTime'] ?? json['endAt'] ?? json['end_time']),
      note: _text(
        json['description'] ?? json['note'] ?? json['notes'] ?? json['reason'],
      ),
      estimatedPay: _number(
        json['payoutAmount'] ?? json['estimatedPay'] ?? json['amount'],
      ),
      rejectReason: _text(json['rejectReason']),
      approvals: decisions is List
          ? List.unmodifiable(
              decisions.whereType<Map<String, dynamic>>().map(
                OvertimeApproval.fromJson,
              ),
            )
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (userId != null) 'userId': userId,
    if (employeeName != null) 'employeeName': employeeName,
    if (date != null) 'overtimeDate': date!.toIso8601String(),
    if (hours != null) 'hours': hours,
    if (status != null) 'status': status,
    if (startAt != null) 'startTime': startAt!.toIso8601String(),
    if (endAt != null) 'endTime': endAt!.toIso8601String(),
    if (note != null) 'description': note,
    if (estimatedPay != null) 'payoutAmount': estimatedPay,
    if (rejectReason != null) 'rejectReason': rejectReason,
    'approvalDecisions': approvals.map((item) => item.toJson()).toList(),
  };
}

class OvertimePage {
  const OvertimePage({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
  });
  final List<OvertimeRecord> items;
  final int page;
  final int total;
  final bool hasMore;
}

/// Lokasi + hasil verifikasi wajah untuk check in/out lembur.
class OvertimePresence {
  const OvertimePresence({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.faceVerificationToken,
    required this.faceCaptureBase64,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final String faceVerificationToken;
  final String faceCaptureBase64;

  Map<String, dynamic> locationJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
  };
}

String? _text(dynamic value) => value?.toString();
double? _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value');
DateTime? _date(dynamic value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  return parsed == null || !parsed.isUtc ? parsed : parsed.toLocal();
}
