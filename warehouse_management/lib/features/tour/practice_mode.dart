/// Thrown when something tries to write data while a practice tour runs.
class PracticeModeWriteBlocked implements Exception {
  const PracticeModeWriteBlocked(this.what);

  final String what;

  @override
  String toString() =>
      'PracticeModeWriteBlocked: $what was called during a practice tour';
}

/// Practice mode: a guided tour is running on the real screens, and nothing
/// may be saved.
///
/// Services and repositories are created without a BuildContext, so the
/// flag is static. TourController sets it; screens check [isActive] at their
/// save call sites, and the repositories and SyncService call [ensureCanWrite]
/// as a backstop.
// ignore: avoid_classes_with_only_static_members
abstract final class PracticeMode {
  /// Set by TourController (and by tests).
  static bool active = false;

  /// True while a practice tour runs.
  static bool get isActive => active;

  /// Throws [PracticeModeWriteBlocked] while practice mode is on.
  static void ensureCanWrite(String what) {
    if (active) throw PracticeModeWriteBlocked(what);
  }
}
