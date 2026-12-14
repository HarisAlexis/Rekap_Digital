import '../utils/formatters.dart';

class DailyRecordModel {
  const DailyRecordModel({
    required this.id,
    required this.cartId,
    required this.businessDate,
    required this.session,
    required this.salesAmount,
    required this.expenseAmount,
    required this.expectedDeposit,
    this.actualDeposit,
    this.differenceAmount,
    this.depositedAt,
    this.notes = '',
    this.recordVersion = 1,
    this.isVoid = false,
    this.isLate = false,
  });

  final String id;
  final String cartId;
  final String businessDate;
  final WorkSession session;
  final int salesAmount;
  final int expenseAmount;
  final int expectedDeposit;
  final int? actualDeposit;
  final int? differenceAmount;
  final String? depositedAt;
  final String notes;
  final int recordVersion;
  final bool isVoid;
  final bool isLate;

  DepositStatus get depositStatus => actualDeposit == null
      ? DepositStatus.belumSetor
      : DepositStatus.sudahSetor;

  ReconciliationStatus get reconciliationStatus {
    if (actualDeposit == null || differenceAmount == null) {
      return ReconciliationStatus.belumDiperiksa;
    }
    if (differenceAmount == 0) return ReconciliationStatus.sesuai;
    if (differenceAmount! < 0) return ReconciliationStatus.kurang;
    return ReconciliationStatus.lebih;
  }

  factory DailyRecordModel.fromJson(Map<String, dynamic> json) {
    final voidRaw = json['is_void'] ?? json['isVoid'];
    final lateRaw = json['is_late'] ?? json['isLate'];
    return DailyRecordModel(
      id: json['id'] as String,
      cartId: (json['cart_id'] ?? json['cartId'] ?? '') as String,
      businessDate:
          (json['business_date'] ?? json['businessDate'] ?? '') as String,
      session: WorkSession.fromCode(json['session'] as String),
      salesAmount: ((json['sales_amount'] ?? json['salesAmount'] ?? 0) as num)
          .toInt(),
      expenseAmount:
          ((json['expense_amount'] ?? json['expenseAmount'] ?? 0) as num)
              .toInt(),
      expectedDeposit:
          ((json['expected_deposit'] ?? json['expectedDeposit'] ?? 0) as num)
              .toInt(),
      actualDeposit: (json['actual_deposit'] ?? json['actualDeposit']) == null
          ? null
          : ((json['actual_deposit'] ?? json['actualDeposit']) as num).toInt(),
      differenceAmount:
          (json['difference_amount'] ?? json['differenceAmount']) == null
          ? null
          : ((json['difference_amount'] ?? json['differenceAmount']) as num)
                .toInt(),
      depositedAt: (json['deposited_at'] ?? json['depositedAt']) as String?,
      notes: (json['notes'] ?? '') as String,
      recordVersion:
          ((json['record_version'] ?? json['recordVersion'] ?? 1) as num)
              .toInt(),
      isVoid: voidRaw == true || voidRaw == 1,
      isLate: lateRaw == true || lateRaw == 1,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'cart_id': cartId,
    'business_date': businessDate,
    'session': session.code,
    'sales_amount': salesAmount,
    'expense_amount': expenseAmount,
    'expected_deposit': expectedDeposit,
    'actual_deposit': actualDeposit,
    'difference_amount': differenceAmount,
    'deposited_at': depositedAt,
    'notes': notes,
    'record_version': recordVersion,
    'is_void': isVoid ? 1 : 0,
    'is_late': isLate,
  };
}
