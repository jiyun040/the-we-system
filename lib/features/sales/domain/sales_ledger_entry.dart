/// 저장값 '가맹'은 매출관리대장에서 '부경'으로 표기함
String salesCategoryLabel(String category) =>
    category == '가맹' ? '부경' : category;

class SalesLedgerEntry {
  const SalesLedgerEntry({
    required this.id,
    required this.projectName,
    required this.contractor,
    required this.partner,
    required this.elevator,
    required this.startDate,
    required this.endDate,
    required this.category,
    required this.billingDate,
    required this.invoiceDate,
    required this.depositDate,
    required this.supplyAmount,
    required this.installment,
    required this.status,
    required this.note,
    this.invoiceIssuer = '협력사',
    this.adjustmentAmount = 0,
    this.adjustmentReason = '',
    this.month,
    this.contractStartDate,
    this.contractEndDate,
    this.recordDate,
    this.isManual = false,
  });

  final String id;
  final String projectName;
  final String contractor;
  final String partner;
  final String elevator;

  /// ERP에서 직접 추가한 항목. PDAM에서 가져온 항목의 호기는 동기화가 덮어쓴다.
  final bool isManual;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? month;
  final DateTime? contractStartDate;
  final DateTime? contractEndDate;

  /// 해당 현장·장비의 PDAM 작업 기록이 처음 생긴 날짜
  final DateTime? recordDate;
  DateTime? get effectiveStartDate {
    if (recordDate == null) return startDate;
    // 계약 시작일과 다른 사용일은 직접 고쳤거나 월별로 정해진 값이므로 그대로 쓴다.
    if (startDate != null &&
        contractStartDate != null &&
        startDate != contractStartDate) {
      return startDate;
    }
    if (startDate == null || recordDate!.isAfter(startDate!)) return recordDate;
    return startDate;
  }

  final String category;
  final DateTime? billingDate;
  final DateTime? invoiceDate;
  final DateTime? depositDate;
  final int supplyAmount;
  final int installment;
  final String status;
  final String note;
  final String invoiceIssuer;

  String get invoiceIssuerType {
    String normalize(String value) => value.replaceAll(RegExp(r'\s+'), '');
    final issuer = normalize(invoiceIssuer);
    if (issuer.isEmpty) return '협력사';
    if (issuer == '시공사') return '시공사';
    if (issuer == '협력사') return '협력사';
    if (normalize(contractor).isNotEmpty && issuer == normalize(contractor)) {
      return '시공사';
    }
    if (normalize(partner).isNotEmpty && issuer == normalize(partner)) {
      return '협력사';
    }
    return '';
  }

  String get invoiceIssuerName => switch (invoiceIssuerType) {
    '시공사' => contractor,
    '협력사' => partner,
    _ => invoiceIssuer.trim(),
  };

  final int adjustmentAmount;
  final String adjustmentReason;

  factory SalesLedgerEntry.fromJson(Map<String, dynamic> json) {
    DateTime? nullableDate(dynamic value) {
      final raw = value?.toString() ?? '';
      return raw.isEmpty ? null : DateTime.tryParse(raw);
    }

    int integer(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
    return SalesLedgerEntry(
      id: json['id']?.toString() ?? '',
      projectName: json['projectName']?.toString() ?? '',
      contractor: json['contractor']?.toString() ?? '',
      partner: json['partner']?.toString() ?? '',
      elevator:
          json['machineNumber']?.toString() ??
          json['elevator']?.toString() ??
          '',
      isManual: json['isManual'] == true,
      startDate: nullableDate(json['startDate']),
      endDate: nullableDate(json['endDate']),
      month: json['month']?.toString(),
      contractStartDate: nullableDate(json['contractStartDate']),
      contractEndDate: nullableDate(json['contractEndDate']),
      recordDate: nullableDate(
        json['recordDate'] ??
            json['firstRecordDate'] ??
            json['recordedAt'] ??
            json['workRecordDate'],
      ),
      category: (() {
        final value = json['category']?.toString() ?? '';
        // 종료 상태로 바뀌어도 저장된 분류(본사/가맹) 유지
        return value;
      })(),
      billingDate: nullableDate(json['billingDate']),
      invoiceDate: nullableDate(json['invoiceDate']),
      depositDate: nullableDate(json['depositDate']),
      supplyAmount: integer(json['supplyAmount']),
      installment: integer(json['installment']),
      status: json['status']?.toString() ?? '신규',
      note: json['note']?.toString() ?? '',
      invoiceIssuer:
          (json['invoiceIssuer']?.toString().trim().isNotEmpty ?? false)
          ? json['invoiceIssuer'].toString().trim()
          : '협력사',
      adjustmentAmount: integer(json['adjustmentAmount'] ?? json['adjustment']),
      adjustmentReason: json['adjustmentReason']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toEditableJson() => {
    if (month?.isNotEmpty ?? false) 'month': month,
    if (isManual) 'elevator': elevator,
    'startDate': startDate?.toIso8601String().substring(0, 10),
    'endDate': endDate?.toIso8601String().substring(0, 10),
    'category': category,
    'billingDate': billingDate?.toIso8601String().substring(0, 10),
    'invoiceDate': invoiceDate?.toIso8601String().substring(0, 10),
    'depositDate': depositDate?.toIso8601String().substring(0, 10),
    'supplyAmount': supplyAmount,
    'installment': installment,
    'status': status,
    'note': note,
    'invoiceIssuer': invoiceIssuer.trim().isEmpty ? '협력사' : invoiceIssuer,
    'adjustmentAmount': adjustmentAmount,
    'adjustmentReason': adjustmentReason,
  };

  SalesLedgerEntry copyWith({
    String? elevator,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? category,
    DateTime? billingDate,
    bool clearBillingDate = false,
    DateTime? invoiceDate,
    bool clearInvoiceDate = false,
    DateTime? depositDate,
    bool clearDepositDate = false,
    int? supplyAmount,
    int? installment,
    String? status,
    String? note,
    String? invoiceIssuer,
    int? adjustmentAmount,
    String? adjustmentReason,
  }) => SalesLedgerEntry(
    id: id,
    projectName: projectName,
    contractor: contractor,
    partner: partner,
    elevator: elevator ?? this.elevator,
    isManual: isManual,
    startDate: clearStartDate ? null : startDate ?? this.startDate,
    endDate: clearEndDate ? null : endDate ?? this.endDate,
    month: month,
    contractStartDate: contractStartDate,
    contractEndDate: contractEndDate,
    recordDate: recordDate,
    category: category ?? this.category,
    billingDate: clearBillingDate ? null : billingDate ?? this.billingDate,
    invoiceDate: clearInvoiceDate ? null : invoiceDate ?? this.invoiceDate,
    depositDate: clearDepositDate ? null : depositDate ?? this.depositDate,
    supplyAmount: supplyAmount ?? this.supplyAmount,
    installment: installment ?? this.installment,
    status: status ?? this.status,
    note: note ?? this.note,
    invoiceIssuer: invoiceIssuer ?? this.invoiceIssuer,
    adjustmentAmount: adjustmentAmount ?? this.adjustmentAmount,
    adjustmentReason: adjustmentReason ?? this.adjustmentReason,
  );
}

List<SalesLedgerEntry> siteDateUpdates(
  Iterable<SalesLedgerEntry> entries,
  SalesLedgerEntry original,
  SalesLedgerEntry changed,
) {
  final billingChanged = original.billingDate != changed.billingDate;
  final invoiceChanged = original.invoiceDate != changed.invoiceDate;
  if (!billingChanged && !invoiceChanged) return const [];
  return entries
      .where(
        (entry) =>
            entry.id != original.id &&
            entry.projectName == original.projectName,
      )
      .map(
        (entry) => entry.copyWith(
          billingDate: billingChanged ? changed.billingDate : entry.billingDate,
          clearBillingDate: billingChanged && changed.billingDate == null,
          invoiceDate: invoiceChanged ? changed.invoiceDate : entry.invoiceDate,
          clearInvoiceDate: invoiceChanged && changed.invoiceDate == null,
        ),
      )
      .toList();
}

class SalesLedgerSummary {
  const SalesLedgerSummary({
    required this.supplyAmount,
    required this.billCount,
    required this.unbilledCount,
    required this.unissuedInvoiceCount,
    required this.unpaidAmount,
  });

  final int supplyAmount;
  final int billCount;
  final int unbilledCount;
  final int unissuedInvoiceCount;
  final int unpaidAmount;

  factory SalesLedgerSummary.fromEntries(Iterable<SalesLedgerEntry> entries) {
    var supplyAmount = 0;
    var billCount = 0;
    var unbilledCount = 0;
    var unissuedInvoiceCount = 0;
    var unpaidAmount = 0;
    for (final entry in entries) {
      supplyAmount += entry.supplyAmount;
      if (entry.billingDate == null) {
        unbilledCount++;
      } else {
        billCount++;
        if (entry.invoiceDate == null) unissuedInvoiceCount++;
        if (entry.depositDate == null) unpaidAmount += entry.supplyAmount;
      }
    }
    return SalesLedgerSummary(
      supplyAmount: supplyAmount,
      billCount: billCount,
      unbilledCount: unbilledCount,
      unissuedInvoiceCount: unissuedInvoiceCount,
      unpaidAmount: unpaidAmount,
    );
  }

  factory SalesLedgerSummary.fromJson(Map<String, dynamic> json) {
    int value(String key) => int.tryParse(json[key]?.toString() ?? '') ?? 0;
    return SalesLedgerSummary(
      supplyAmount: value('supplyAmount'),
      billCount: value('billCount'),
      unbilledCount: value('unbilledCount'),
      unissuedInvoiceCount: value('unissuedInvoiceCount'),
      unpaidAmount: value('unpaidAmount'),
    );
  }
}

class SalesStatement {
  const SalesStatement({
    required this.projectName,
    required this.items,
    this.noteOptions = const {},
    this.billingType = '일대',
    this.recipient,
  });
  final String projectName;
  final List<SalesLedgerEntry> items;
  final Set<String> noteOptions;
  final String billingType;

  /// 직접 수정한 수신처. 없으면 계산서 발행처 이름을 쓴다.
  final String? recipient;

  String get recipientName =>
      recipient ?? items.firstOrNull?.invoiceIssuerName ?? '';

  SalesStatement copyWith({
    Set<String>? noteOptions,
    String? billingType,
    String? recipient,
  }) => SalesStatement(
    projectName: projectName,
    items: items,
    noteOptions: noteOptions ?? this.noteOptions,
    billingType: billingType ?? this.billingType,
    recipient: recipient ?? this.recipient,
  );
}
