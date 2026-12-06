import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import '../../../stock/domain/entities/item.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/invoice_payment_rail.dart';

enum DiscountType { amount, percentage }

class InvoiceItem extends Equatable {
  final int? id;
  final Item item;
  /// Quantity in **base units** (legacy integer stock deduction).
  final int quantity;
  /// Price **per base unit**.
  final double unitPrice;

  final String type; // 'product' | 'service'
  final String? serviceMeta; // JSON snapshot
  final String? syncId;
  final double? printPrice;
  final int returnedQuantity;
  final bool isReplacement;

  /// F5-lite UOM snapshot (in-memory cart / session display).
  final String? sellingUnitId;
  final String? sellingUnitAbbr;
  final String? sellingUnitName;
  final String? baseUnitAbbr;
  /// Cashier-entered selling units for this line (not base).
  final int? enteredSellingQty;
  final String? conversionToBase;
  /// Display price per selling unit (override or derived).
  final double? displaySellingUnitPrice;

  const InvoiceItem({
    this.id,
    required this.item,
    required this.quantity,
    required this.unitPrice,
    this.type = 'product',
    this.serviceMeta,
    this.syncId,
    this.printPrice,
    this.returnedQuantity = 0,
    this.isReplacement = false,
    this.sellingUnitId,
    this.sellingUnitAbbr,
    this.sellingUnitName,
    this.baseUnitAbbr,
    this.enteredSellingQty,
    this.conversionToBase,
    this.displaySellingUnitPrice,
  });

  double get total => quantity * unitPrice;
  double get totalPrint => quantity * (printPrice ?? unitPrice);

  bool get hasUomSnapshot =>
      sellingUnitId != null && sellingUnitId!.isNotEmpty && enteredSellingQty != null;

  /// Whole base units represented by one selling unit (1 when unknown / 1:1).
  int get baseUnitsPerSelling {
    if (conversionToBase == null || conversionToBase!.isEmpty) return 1;
    if (enteredSellingQty == null || enteredSellingQty! <= 0) return 1;
    final per = quantity ~/ enteredSellingQty!;
    return per > 0 ? per : 1;
  }

  String? get uomCartSubtitle {
    if (!hasUomSnapshot) return null;
    final sellAbbr = sellingUnitAbbr ?? 'unit';
    final base = (baseUnitAbbr == null || baseUnitAbbr!.isEmpty) ? 'base' : baseUnitAbbr!;
    return '$enteredSellingQty $sellAbbr (= $quantity $base)';
  }

  InvoiceItem copyWith({
    int? id,
    Item? item,
    int? quantity,
    double? unitPrice,
    String? type,
    String? serviceMeta,
    String? syncId,
    double? printPrice,
    int? returnedQuantity,
    String? sellingUnitId,
    String? sellingUnitAbbr,
    String? sellingUnitName,
    String? baseUnitAbbr,
    int? enteredSellingQty,
    String? conversionToBase,
    double? displaySellingUnitPrice,
    bool clearUom = false,
  }) {
    return InvoiceItem(
      id: id ?? this.id,
      item: item ?? this.item,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      type: type ?? this.type,
      serviceMeta: serviceMeta ?? this.serviceMeta,
      syncId: syncId ?? this.syncId,
      printPrice: printPrice ?? this.printPrice,
      returnedQuantity: returnedQuantity ?? this.returnedQuantity,
      isReplacement: this.isReplacement,
      sellingUnitId: clearUom ? null : (sellingUnitId ?? this.sellingUnitId),
      sellingUnitAbbr: clearUom ? null : (sellingUnitAbbr ?? this.sellingUnitAbbr),
      sellingUnitName: clearUom ? null : (sellingUnitName ?? this.sellingUnitName),
      baseUnitAbbr: clearUom ? null : (baseUnitAbbr ?? this.baseUnitAbbr),
      enteredSellingQty: clearUom ? null : (enteredSellingQty ?? this.enteredSellingQty),
      conversionToBase: clearUom ? null : (conversionToBase ?? this.conversionToBase),
      displaySellingUnitPrice:
          clearUom ? null : (displaySellingUnitPrice ?? this.displaySellingUnitPrice),
    );
  }

  @override
  List<Object?> get props => [
        id,
        item,
        quantity,
        unitPrice,
        type,
        serviceMeta,
        syncId,
        printPrice,
        returnedQuantity,
        isReplacement,
        sellingUnitId,
        sellingUnitAbbr,
        sellingUnitName,
        baseUnitAbbr,
        enteredSellingQty,
        conversionToBase,
        displaySellingUnitPrice,
      ];
}

class Invoice extends Equatable {
  final int? id;
  final String invoiceNumber;
  final DateTime dateCreated;
  final List<InvoiceItem> items;
  final double subtotal;
  final double taxAmount;
  final double discountAmount;
  final DiscountType discountType;
  final double totalAmount;
  final String paymentStatus;
  final double amountPaid;
  final double balanceAmount;
  final String? customerName;
  final String? customerId;
  final String? customerPhone;
  final String? customerAddress;
  final String? paymentMethod; // 'Cash', 'POS', 'Transfer'
  final String? paymentReference; // Company bank transfer proof
  final int? staffId;
  final String? staffName;
  final String? syncId;
  final double? totalPrintAmount;

  // School Mode Extensions
  final String businessMode;
  final int? studentId;
  final int? classId;
  final int? termId;
  final int? academicYearId;
  final String? admissionNumber;
  final String? className;
  final String? termName;
  final String? academicYearName;
  final Uint8List? studentImage;
  final String? warrantyDuration;
  final double changeGiven;

  const Invoice({
    this.id,
    required this.invoiceNumber,
    required this.dateCreated,
    required this.items,
    required this.subtotal,
    required this.taxAmount,
    required this.discountAmount,
    this.discountType = DiscountType.amount,
    required this.totalAmount,
    required this.paymentStatus,
    this.amountPaid = 0.0,
    this.balanceAmount = 0.0,
    this.customerName,
    this.customerId,
    this.customerPhone,
    this.customerAddress,
    this.paymentMethod,
    this.paymentReference,
    this.staffId,
    this.staffName,
    this.syncId,
    this.totalPrintAmount,
    this.businessMode = 'retail',
    this.studentId,
    this.classId,
    this.termId,
    this.academicYearId,
    this.admissionNumber,
    this.className,
    this.termName,
    this.academicYearName,
    this.studentImage,
    this.warrantyDuration,
    this.changeGiven = 0.0,
  });

  bool get isPendingPayment => paymentStatus.toLowerCase() == 'pending';

  bool get isRolledForward =>
      paymentStatus.toLowerCase().contains('roll');

  /// True when paid covers the billed total at 2 decimal places (ignores tax float dust).
  bool get isFullySettled {
    if (isPendingPayment || isPayLaterPaymentMethod(paymentMethod)) return false;
    final paid = CurrencyFormatter.roundMoney(amountPaid);
    final total = CurrencyFormatter.roundMoney(totalAmount);
    final balance = CurrencyFormatter.roundMoney(balanceAmount);
    return paid >= total || balance <= 0;
  }

  String get displayPaymentStatus {
    if (isPendingPayment) return 'Submitted';
    if (isRolledForward) return 'Rolled Forward';
    if (isPayLaterPaymentMethod(paymentMethod)) return 'Unpaid';
    if (isFullySettled) return 'Paid';
    if (CurrencyFormatter.roundMoney(amountPaid) > 0) return 'Partial';
    return paymentStatus.isEmpty ? 'Unpaid' : paymentStatus;
  }

  double get displayBalance {
    if (isFullySettled) return 0.0;
    if (isPayLaterPaymentMethod(paymentMethod)) {
      return CurrencyFormatter.roundMoney(totalAmount);
    }
    return CurrencyFormatter.roundMoney((totalAmount - amountPaid).clamp(0.0, double.infinity));
  }

  bool get isPaymentSlip => invoiceNumber.toUpperCase().startsWith('PMT-');

  /// Bills only. Payment slips and credit/return rows must not move sales totals.
  bool get countsTowardSales => !isPaymentSlip && totalAmount >= 0;

  /// Money actually received. Pending checkout (awaiting transfer/VA confirm) is 0.
  double get collectedAmount {
    if (isPendingPayment) return 0;
    if (isPayLaterPaymentMethod(paymentMethod)) return 0;
    return CurrencyFormatter.roundMoney(amountPaid);
  }

  /// Still owed, including the full total of pending invoices.
  /// Uses the smaller of (total − paid) and stored balance so a previous-term
  /// roll-forward can close old debt without counting it as new cash collected.
  double get outstandingAmount {
    if (isPendingPayment || isPayLaterPaymentMethod(paymentMethod)) {
      return CurrencyFormatter.roundMoney(totalAmount);
    }
    final fromPaid = CurrencyFormatter.roundMoney(
        (totalAmount - amountPaid).clamp(0.0, double.infinity));
    final fromBalance =
        CurrencyFormatter.roundMoney(balanceAmount.clamp(0.0, double.infinity));
    return fromPaid < fromBalance ? fromPaid : fromBalance;
  }

  @override
  List<Object?> get props => [
        id,
        invoiceNumber,
        dateCreated,
        items,
        subtotal,
        taxAmount,
        discountAmount,
        totalAmount,
        paymentStatus,
        amountPaid,
        balanceAmount,
        customerName,
        customerId,
        customerPhone,
        customerAddress,
        paymentMethod,
        paymentReference,
        staffId,
        staffName,
        syncId,
        totalPrintAmount,
        businessMode,
        studentId,
        classId,
        termId,
        academicYearId,
        admissionNumber,
        className,
        termName,
        academicYearName,
        studentImage,
        warrantyDuration,
        changeGiven,
      ];

  Invoice copyWith({
    int? id,
    String? invoiceNumber,
    DateTime? dateCreated,
    List<InvoiceItem>? items,
    double? subtotal,
    double? taxAmount,
    double? discountAmount,
    DiscountType? discountType,
    double? totalAmount,
    String? paymentStatus,
    double? amountPaid,
    double? balanceAmount,
    String? customerName,
    String? customerId,
    String? customerPhone,
    String? customerAddress,
    String? paymentMethod,
    String? paymentReference,
    int? staffId,
    String? staffName,
    String? syncId,
    double? totalPrintAmount,
    String? businessMode,
    int? studentId,
    int? classId,
    int? termId,
    int? academicYearId,
    String? admissionNumber,
    String? className,
    String? termName,
    String? academicYearName,
    Uint8List? studentImage,
    String? warrantyDuration,
    double? changeGiven,
  }) {
    return Invoice(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      dateCreated: dateCreated ?? this.dateCreated,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      taxAmount: taxAmount ?? this.taxAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      discountType: discountType ?? this.discountType,
      totalAmount: totalAmount ?? this.totalAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      amountPaid: amountPaid ?? this.amountPaid,
      balanceAmount: balanceAmount ?? this.balanceAmount,
      customerName: customerName ?? this.customerName,
      customerId: customerId ?? this.customerId,
      customerPhone: customerPhone ?? this.customerPhone,
      customerAddress: customerAddress ?? this.customerAddress,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentReference: paymentReference ?? this.paymentReference,
      staffId: staffId ?? this.staffId,
      staffName: staffName ?? this.staffName,
      syncId: syncId ?? this.syncId,
      totalPrintAmount: totalPrintAmount ?? this.totalPrintAmount,
      businessMode: businessMode ?? this.businessMode,
      studentId: studentId ?? this.studentId,
      classId: classId ?? this.classId,
      termId: termId ?? this.termId,
      academicYearId: academicYearId ?? this.academicYearId,
      admissionNumber: admissionNumber ?? this.admissionNumber,
      className: className ?? this.className,
      termName: termName ?? this.termName,
      academicYearName: academicYearName ?? this.academicYearName,
      studentImage: studentImage ?? this.studentImage,
      warrantyDuration: warrantyDuration ?? this.warrantyDuration,
      changeGiven: changeGiven ?? this.changeGiven,
    );
  }
}
