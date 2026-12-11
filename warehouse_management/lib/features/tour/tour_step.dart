import 'package:flutter/foundation.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';

/// One coach-mark step: highlight the widget registered as [targetId] with
/// a callout showing [text].
@immutable
class TourStep {
  const TourStep({
    required this.targetId,
    required this.text,
    this.tapTargetToContinue = true,
    this.passThrough = true,
    this.onEnter,
  });

  /// Id a screen registers with a TourTarget.
  final String targetId;
  final String text;

  /// The user must tap the highlighted target to go on (taps elsewhere are
  /// ignored). When false, a tap anywhere continues.
  final bool tapTargetToContinue;

  /// The tap reaches the real widget (opens the form, focuses the field…).
  /// When false the target is only shown: the tap continues the tour but
  /// does not press the widget under it.
  final bool passThrough;

  /// Runs when the step becomes current.
  final VoidCallback? onEnter;
}

/// A guided tour: its intro dialog content and steps.
@immutable
class TourDefinition {
  const TourDefinition({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.startLabel,
    required this.steps,
    this.practice = true,
  });

  final String id;
  final HkIcons icon;
  final String title;
  final String description;
  final String startLabel;
  final List<TourStep> steps;

  /// Runs in practice mode: nothing is saved.
  final bool practice;
}

/// Target ids the four training tours use. Screens wrap the widget with
/// `TourTarget(id: TourIds.…)`.
abstract final class TourIds {
  // a) পণ্য যোগ
  static const productAdd = 'product.add';
  static const productName = 'product.name';
  static const productSalePrice = 'product.salePrice';
  static const productStock = 'product.stock';
  static const productBuyPrice = 'product.buyPrice';
  static const productSave = 'product.save';
  // b) বিক্রি
  static const sellFirstProduct = 'sell.firstProduct';
  static const sellCartBar = 'sell.cartBar';
  static const sellQuantity = 'sell.quantity';
  static const sellContinue = 'sell.continue';
  static const sellCash = 'sell.cash';
  static const sellConfirm = 'sell.confirm';
  // c) বাকির খাতা
  static const dueSummary = 'due.summary';
  static const dueSampleCustomer = 'due.sampleCustomer';
  static const dueGive = 'due.give';
  static const dueAmount = 'due.amount';
  static const dueSave = 'due.save';
  // d) ব্যবসার রিপোর্ট
  static const reportIncomeExpense = 'report.incomeExpense';
  static const reportSales = 'report.sales';
  static const reportProfit = 'report.profit';

  /// Id of the practice-only sample rows (never saved).
  static const practiceSampleId = 'practice-sample';
}
