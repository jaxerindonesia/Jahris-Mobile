/// Jenis transaksi pemakaian kas kecil di backend.
enum PettyCashTxType {
  expense('EXPENSE', 'Pengeluaran'),
  topUp('TOP_UP', 'Tambahan Dana'),
  returned('RETURN', 'Pengembalian');

  const PettyCashTxType(this.code, this.label);

  final String code;
  final String label;

  static PettyCashTxType parse(String? value) =>
      switch ((value ?? '').toUpperCase()) {
        'TOP_UP' => topUp,
        'RETURN' => returned,
        _ => expense,
      };
}

/// Satu baris pemakaian dana (`PettyCashUsage`).
class PettyCashUsage {
  const PettyCashUsage({
    required this.id,
    required this.description,
    required this.amount,
    required this.type,
    this.usageDate,
    this.receiptUrls = const [],
  });

  final String id;
  final String description;
  final num amount;
  final PettyCashTxType type;
  final DateTime? usageDate;
  final List<String> receiptUrls;

  factory PettyCashUsage.fromJson(Map<String, dynamic> json) {
    final receipts = json['receiptUrls'];
    final legacy = json['receiptUrl'];
    return PettyCashUsage(
      id: json['id']?.toString() ?? '',
      description: json['description']?.toString() ?? '-',
      amount: _number(json['amount']) ?? 0,
      type: PettyCashTxType.parse(json['transactionType']?.toString()),
      usageDate: _date(json['usageDate'] ?? json['createdAt']),
      receiptUrls: List.unmodifiable([
        if (receipts is List) ...receipts.map((item) => '$item'),
        if (legacy is String && (receipts is! List || receipts.isEmpty)) legacy,
      ]),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'description': description,
    'amount': amount,
    'transactionType': type.code,
    'usageDate': usageDate?.toIso8601String(),
    'receiptUrls': receiptUrls,
  };
}

/// Dana kas kecil yang diberikan ke karyawan (`PettyCash`).
class PettyCashFund {
  const PettyCashFund({
    required this.id,
    required this.userId,
    required this.employeeName,
    required this.purpose,
    required this.category,
    required this.amount,
    required this.status,
    this.transferDate,
    this.usages = const [],
  });

  final String id;
  final String userId;
  final String employeeName;
  final String purpose;
  final String category;

  /// Dana awal yang ditransfer.
  final num amount;
  final String status;
  final DateTime? transferDate;
  final List<PettyCashUsage> usages;

  bool get isVoid => status.toUpperCase() == 'VOID';

  num get topUp => usages
      .where((item) => item.type == PettyCashTxType.topUp)
      .fold<num>(0, (sum, item) => sum + item.amount);

  num get spent => usages
      .where((item) => item.type != PettyCashTxType.topUp)
      .fold<num>(0, (sum, item) => sum + item.amount);

  /// Sama dengan perhitungan backend: dana + top up − pengeluaran − pengembalian.
  num get balance => amount + topUp - spent;

  factory PettyCashFund.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final usages = json['usages'];
    return PettyCashFund(
      id: json['id']?.toString() ?? '',
      userId:
          json['userId']?.toString() ??
          (user is Map<String, dynamic> ? user['id']?.toString() : null) ??
          '',
      employeeName: user is Map<String, dynamic>
          ? user['name']?.toString() ?? '-'
          : json['employeeName']?.toString() ?? '-',
      purpose: json['purpose']?.toString() ?? 'Kas kecil',
      category: json['category']?.toString() ?? '-',
      amount: _number(json['amount']) ?? 0,
      status: json['status']?.toString() ?? '',
      transferDate: _date(json['transferDate'] ?? json['createdAt']),
      usages: usages is List
          ? List.unmodifiable(
              usages.whereType<Map<String, dynamic>>().map(
                PettyCashUsage.fromJson,
              ),
            )
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'user': {'id': userId, 'name': employeeName},
    'purpose': purpose,
    'category': category,
    'amount': amount,
    'status': status,
    'transferDate': transferDate?.toIso8601String(),
    'usages': usages.map((item) => item.toJson()).toList(),
  };
}

/// Baris transaksi untuk daftar "Transaksi Terakhir" (dana masuk atau
/// pemakaian), diturunkan dari [PettyCashFund].
class PettyCashRecord {
  const PettyCashRecord({
    this.id,
    this.fundId,
    this.employeeName,
    this.purpose,
    this.category,
    this.amount,
    this.date,
    this.status,
    this.type,
  });

  final String? id;
  final String? fundId;
  final String? employeeName;
  final String? purpose;
  final String? category;
  final num? amount;
  final DateTime? date;
  final String? status;

  /// Jenis transaksi: `in` (dana masuk / top up) atau `out` (keluar).
  final String? type;

  bool get isIncome => type == 'in';

  static List<PettyCashRecord> fromFund(PettyCashFund fund) => [
    PettyCashRecord(
      id: fund.id,
      fundId: fund.id,
      employeeName: fund.employeeName,
      purpose: 'Dana masuk · ${fund.purpose}',
      category: fund.category,
      amount: fund.amount,
      date: fund.transferDate,
      status: fund.status,
      type: 'in',
    ),
    for (final usage in fund.usages)
      PettyCashRecord(
        id: usage.id,
        fundId: fund.id,
        employeeName: fund.employeeName,
        purpose: usage.type == PettyCashTxType.expense
            ? usage.description
            : '${usage.type.label} · ${usage.description}',
        category: fund.category,
        amount: usage.amount,
        date: usage.usageDate,
        status: fund.status,
        type: usage.type == PettyCashTxType.topUp ? 'in' : 'out',
      ),
  ];

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (fundId != null) 'fundId': fundId,
    if (employeeName != null) 'employeeName': employeeName,
    if (purpose != null) 'purpose': purpose,
    if (category != null) 'category': category,
    if (amount != null) 'amount': amount,
    if (date != null) 'date': date!.toIso8601String(),
    if (status != null) 'status': status,
    if (type != null) 'type': type,
  };
}

class PettyCashPage {
  const PettyCashPage({
    required this.funds,
    required this.page,
    required this.total,
    required this.hasMore,
  });
  final List<PettyCashFund> funds;
  final int page;
  final int total;
  final bool hasMore;
}

/// Data form "Catat Keluar".
class PettyCashUsageRequest {
  const PettyCashUsageRequest({
    required this.fundId,
    required this.type,
    required this.amount,
    required this.description,
    required this.usageDate,
    this.receiptPaths = const [],
  });

  static const maxReceipts = 5;

  final String fundId;
  final PettyCashTxType type;
  final num amount;
  final String description;
  final DateTime usageDate;
  final List<String> receiptPaths;
}

num? _number(dynamic value) => value is num ? value : num.tryParse('$value');
DateTime? _date(dynamic value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  return parsed == null || !parsed.isUtc ? parsed : parsed.toLocal();
}

/// Ringkasan saldo seluruh dana aktif yang sudah dimuat.
class PettyCashSummary {
  const PettyCashSummary({required this.income, required this.expense});

  factory PettyCashSummary.fromFunds(List<PettyCashFund> funds) {
    num income = 0;
    num expense = 0;
    for (final fund in funds.where((item) => !item.isVoid)) {
      income += fund.amount + fund.topUp;
      expense += fund.spent;
    }
    return PettyCashSummary(income: income, expense: expense);
  }

  final num income;
  final num expense;

  num get balance => income - expense;

  /// Porsi kas yang sudah terpakai (0..1).
  double get usedRatio =>
      income <= 0 ? 0 : (expense / income).clamp(0, 1).toDouble();
}
