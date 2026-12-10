/// Display rules for the owner's name and phone on the Settings profile card.
///
/// Phone sign-up creates a synthetic login address like
/// `phone-8801XXXXXXXXX@halkhata.app`, and the profile name can default to
/// that address. It must never be shown to the user.

final RegExp _syntheticLogin =
    RegExp(r'^phone-(\d+)@halkhata\.app$', caseSensitive: false);

/// True when [value] is empty or is a login address rather than a real name.
bool _isUnusableName(String? value) {
  final v = value?.trim() ?? '';
  return v.isEmpty || v.contains('@') || v.toLowerCase().startsWith('phone-');
}

/// The owner's name, else the shop name, else null (caller shows "নাম যোগ করুন").
String? profileDisplayName({String? ownerName, String? shopName}) {
  if (!_isUnusableName(ownerName)) return ownerName!.trim();
  if (!_isUnusableName(shopName)) return shopName!.trim();
  return null;
}

/// The phone as "+880 1XXX-XXXXXX". Falls back to the number inside a
/// synthetic login [email]. Returns null when no number is known.
String? profileDisplayPhone({String? phone, String? email}) {
  var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) {
    final match = _syntheticLogin.firstMatch((email ?? '').trim());
    if (match != null) digits = match.group(1)!;
  }
  if (digits.isEmpty) return null;

  // Normalise to the 10-digit national number after the 0/880 prefix.
  if (digits.startsWith('880')) {
    digits = digits.substring(3);
  } else if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (digits.length != 10) {
    // Not a Bangladeshi mobile number; show it as entered.
    return (phone ?? '').trim().isNotEmpty ? phone!.trim() : '+$digits';
  }
  return '+880 ${digits.substring(0, 4)}-${digits.substring(4)}';
}
