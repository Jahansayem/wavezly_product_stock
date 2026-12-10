/// Totals for the বাকির খাতা (due ledger) and the Home due cell.
///
/// A customer's `totalDue` is positive when the customer owes the shop
/// (বাকি পাবো) and negative when the shop owes the customer (বাকি দিবো).
class DueTotals {
  const DueTotals({required this.toReceive, required this.toGive});

  /// Sum of what customers owe the shop (পাবো). Always >= 0.
  final double toReceive;

  /// Sum of what the shop owes customers (দিবো). Always >= 0.
  final double toGive;

  /// Positive: net পাবো. Negative: net দিবো.
  double get net => toReceive - toGive;

  Map<String, double> toMap() => {
        'toReceive': toReceive,
        'toGive': toGive,
        'netTotal': net,
      };
}

/// The single place that turns customer balances into ledger totals.
DueTotals computeDueTotals(Iterable<double> balances) {
  double toReceive = 0.0;
  double toGive = 0.0;
  for (final balance in balances) {
    if (balance > 0) {
      toReceive += balance;
    } else if (balance < 0) {
      toGive += -balance;
    }
  }
  return DueTotals(toReceive: toReceive, toGive: toGive);
}
