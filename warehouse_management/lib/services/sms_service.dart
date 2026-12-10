import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/services/user_service.dart';
import 'package:wavezly/utils/number_formatter.dart';

/// SMS service.
///
/// Customer SMS (marketing, sale receipts, due notices) go through the
/// `send_sms` Supabase Edge Function, which holds the bulksmsbd.net key and
/// charges the shop's SMS credits ([sendViaServer]).
///
/// OTP still calls bulksmsbd.net directly from the app ([sendOTP]): login
/// happens before there is a session to authenticate the function call.
class SmsService {
  // API Configuration (OTP only)
  static const String _apiUrl = 'http://bulksmsbd.net/api/smsapi';
  static const String _apiKey = '0PZE9ZsVOBNCjRuT4Ybs';
  static const String _senderId = '8809617611031';
  static const String _brandName = 'Halkhata';

  // OTP Configuration
  static const int _otpLength = 6;
  static const Duration _otpExpiry = Duration(minutes: 5);
  static const int _maxOtpRetries = 3;

  // OTP Cache (in-memory)
  static final Map<String, OtpEntry> _otpCache = {};
  static final Map<String, int> _otpAttempts = {};

  // Error code to Bengali message mapping
  static final Map<String, String> _errorMessages = {
    '202': 'SMS পাঠানো হয়েছে',
    '1001': 'ভুল নম্বর',
    '1002': 'Sender ID সমস্যা',
    '1003': 'সব তথ্য দিন',
    '1005': 'সার্ভার সমস্যা',
    '1006': 'Balance নেই',
    '1007': 'Balance কম',
    '1008': 'ভুল API Key',
    '1009': 'Sender ID inactive',
    '1010': 'API Key সমস্যা',
    '1011': 'User খুঁজে পাওয়া যায়নি',
    '1012': 'নম্বর সমস্যা',
    '1013': 'নম্বর ফরম্যাট ভুল',
    '1014': 'বার্তা খালি',
    '1015': 'বার্তা অনেক বড়',
    '1016': 'ভুল Sender ID',
    '1017': 'SMS পাঠানো যায়নি',
    '1018': 'Connection সমস্যা',
    '1019': 'Request সমস্যা',
    '1020': 'নম্বর সমস্যা',
    '1021': 'নম্বর inactive',
    '1022': 'নম্বর খালি',
    '1031': 'Account verify করুন',
    '1032': 'API limit exceeded',
  };

  /// Generate a random 6-digit OTP
  String generateOTP() {
    final random = Random.secure();
    final otp = (random.nextInt(900000) + 100000).toString();
    return otp;
  }

  /// Send OTP to phone number
  Future<SmsResponse> sendOTP(String phone, String otp) async {
    final formattedPhone = _formatPhoneForAPI(phone);

    // Check rate limiting
    final attempts = _otpAttempts[formattedPhone] ?? 0;
    if (attempts >= _maxOtpRetries) {
      return SmsResponse(
        success: false,
        message: 'অনেকবার চেষ্টা করা হয়েছে। কিছুক্ষণ পরে আবার চেষ্টা করুন',
        code: 'RATE_LIMIT',
      );
    }

    // Store OTP in cache
    _otpCache[formattedPhone] = OtpEntry(
      otp,
      DateTime.now().add(_otpExpiry),
    );

    // Increment attempt counter
    _otpAttempts[formattedPhone] = attempts + 1;

    // Reset attempt counter after 1 hour
    Future.delayed(const Duration(hours: 1), () {
      _otpAttempts.remove(formattedPhone);
    });

    // Send SMS
    final message = 'Your $_brandName OTP is $otp';
    final response = await sendSms(formattedPhone, message);

    if (!response.success) {
      // Remove from cache if send failed
      _otpCache.remove(formattedPhone);
    }

    return response;
  }

  /// Verify OTP code
  Future<bool> verifyOTP(String phone, String otp) async {
    final formattedPhone = _formatPhoneForAPI(phone);

    // Clean expired OTPs
    _cleanExpiredOTPs();

    // Check if OTP exists
    final entry = _otpCache[formattedPhone];
    if (entry == null) {
      debugPrint('OTP not found for phone: $formattedPhone');
      return false;
    }

    // Check expiry
    if (entry.expiresAt.isBefore(DateTime.now())) {
      debugPrint('OTP expired for phone: $formattedPhone');
      _otpCache.remove(formattedPhone);
      return false;
    }

    // Verify OTP
    final isValid = entry.otp == otp;

    if (isValid) {
      // Remove from cache after successful verification
      _otpCache.remove(formattedPhone);
      _otpAttempts.remove(formattedPhone);
    }

    return isValid;
  }

  /// Send generic SMS
  Future<SmsResponse> sendSms(String phone, String message) async {
    try {
      final formattedPhone = _formatPhoneForAPI(phone);

      // Validate phone
      if (!_isValidBangladeshPhone(formattedPhone)) {
        return SmsResponse(
          success: false,
          message: 'ভুল নম্বর ফরম্যাট',
          code: 'INVALID_PHONE',
        );
      }

      // Build request URL
      final encodedMessage = Uri.encodeComponent(message);
      final url = Uri.parse(
        '$_apiUrl?api_key=$_apiKey&type=text&number=$formattedPhone&senderid=$_senderId&message=$encodedMessage',
      );

      debugPrint('Sending SMS to: $formattedPhone');

      // Make API request
      final response = await http.get(url).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw Exception('Request timeout');
        },
      );

      debugPrint('SMS API Response: ${response.statusCode} - ${response.body}');

      // Parse response
      if (response.statusCode == 200) {
        try {
          final jsonResponse = json.decode(response.body);
          final responseCode = jsonResponse['response_code']?.toString() ?? '';

          // Success code is 202
          if (responseCode == '202') {
            return SmsResponse(
              success: true,
              message: 'SMS পাঠানো হয়েছে',
              code: responseCode,
            );
          } else {
            // Error response
            final errorMessage =
                _errorMessages[responseCode] ?? 'SMS পাঠানো যায়নি ($responseCode)';
            return SmsResponse(
              success: false,
              message: errorMessage,
              code: responseCode,
            );
          }
        } catch (e) {
          debugPrint('Error parsing SMS response: $e');
          return SmsResponse(
            success: false,
            message: 'Response parse সমস্যা',
            code: 'PARSE_ERROR',
          );
        }
      } else {
        return SmsResponse(
          success: false,
          message: 'Server সমস্যা (${response.statusCode})',
          code: 'HTTP_${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('SMS sending error: $e');
      return SmsResponse(
        success: false,
        message: 'Network সমস্যা: ${e.toString()}',
        code: 'NETWORK_ERROR',
      );
    }
  }

  /// Send due notification SMS with Bengali format
  /// Format: ({Brand}) {নিয়েছেন/দিয়েছেন} {TransactionAmount} টাকা।
  ///         মোট {জমা আছে/পাবেন} {BalanceAmount} টাকা।
  ///         - {ShopName} ({ShopNumber})
  Future<SmsResponse> sendDueNotification({
    required String phone,
    required String customerName,
    required double transactionAmount,
    required double currentBalance,
    required String transactionType,
    String? shopName,
    String? shopPhone,
  }) async {
    String message;

    switch (transactionType.toLowerCase()) {
      case 'received':
        // Customer paid money to shop
        message = _buildDueTransactionMessage(
          customerName: customerName,
          transactionAmount: transactionAmount,
          currentBalance: currentBalance,
          verb: 'নিয়েছেন',
          shopName: shopName,
          shopPhone: shopPhone,
        );
        break;

      case 'given':
        // Shop gave credit to customer
        message = _buildDueTransactionMessage(
          customerName: customerName,
          transactionAmount: transactionAmount,
          currentBalance: currentBalance,
          verb: 'দিয়েছেন',
          shopName: shopName,
          shopPhone: shopPhone,
        );
        break;

      case 'reminder':
        // Reminder for existing due
        message = _buildDueReminderMessage(
          customerName: customerName,
          currentBalance: currentBalance,
          shopName: shopName,
          shopPhone: shopPhone,
        );
        break;

      case 'paid':
        // Due fully paid (balance is zero)
        message = _buildDuePaidMessage(
          customerName: customerName,
          shopName: shopName,
          shopPhone: shopPhone,
        );
        break;

      default:
        message = _buildDueTransactionMessage(
          customerName: customerName,
          transactionAmount: transactionAmount,
          currentBalance: currentBalance,
          verb: 'নিয়েছেন',
          shopName: shopName,
          shopPhone: shopPhone,
        );
    }

    return await sendViaServer(
      kind: SmsKind.due,
      messages: [SmsOutgoing(phone: phone, name: customerName, text: message)],
    );
  }

  /// The shop's name and phone for the SMS signature line
  /// (`- দোকানের নাম (01XXXXXXXXX)`).
  static Future<ShopIdentity> loadShopIdentity() async {
    final userService = UserService();
    var name = 'Halkhata';
    String? phone;
    try {
      name = await userService.getShopNameWithFallback();
    } catch (e) {
      debugPrint('Could not load shop name for SMS: $e');
    }
    try {
      final raw = (await userService.getCurrentUserProfile())?.phone;
      if (raw != null && raw.trim().isNotEmpty) {
        var digits = raw.replaceAll(RegExp(r'\D'), '');
        if (digits.startsWith('880')) digits = digits.substring(2);
        phone = digits.isEmpty ? null : digits;
      }
    } catch (e) {
      debugPrint('Could not load shop phone for SMS: $e');
    }
    return ShopIdentity(name: name, phone: phone);
  }

  /// Send the sale receipt SMS for a completed sale.
  ///
  /// [dueAmount] > 0 adds the unpaid part to the message.
  Future<SmsResponse> sendSaleReceipt({
    required String phone,
    required double totalAmount,
    String? customerName,
    String? saleNumber,
    String? saleId,
    double dueAmount = 0,
    String? shopName,
    String? shopPhone,
  }) {
    final total = NumberFormatter.formatCurrencyInt(totalAmount);
    final lines = <String>[
      saleNumber != null && saleNumber.isNotEmpty
          ? 'আপনার ক্রয় $total (রসিদ $saleNumber)।'
          : 'আপনার ক্রয় $total।',
      if (dueAmount > 0)
        'বাকি ${NumberFormatter.formatCurrencyInt(dueAmount)}।',
      'ধন্যবাদ।',
      _buildShopIdentity(shopName, shopPhone),
    ];
    return sendViaServer(
      kind: SmsKind.receipt,
      messages: [
        SmsOutgoing(phone: phone, name: customerName, text: lines.join('\n')),
      ],
      saleId: saleId,
    );
  }

  /// Send SMS through the `send_sms` Edge Function.
  ///
  /// Each message carries its own text, so personalized bulk messages
  /// (বাকি রিমাইন্ডার) cost one call. The function charges credits per
  /// segment and refunds the ones the provider rejects.
  Future<SmsResponse> sendViaServer({
    required SmsKind kind,
    required List<SmsOutgoing> messages,
    String? saleId,
  }) async {
    if (messages.isEmpty) {
      return SmsResponse(
          success: false, message: 'কোনো নম্বর নেই', code: 'NO_RECIPIENTS');
    }
    try {
      final response = await SupabaseConfig.client.functions.invoke(
        'send_sms',
        body: {
          'kind': kind.name,
          'messages': messages.map((m) => m.toJson()).toList(),
          if (saleId != null) 'sale_id': saleId,
        },
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
      return SmsResponse.fromServer(data);
    } on FunctionException catch (e) {
      final details = e.details is Map
          ? Map<String, dynamic>.from(e.details as Map)
          : <String, dynamic>{};
      if (e.status == 402 || details['error'] == 'insufficient_credits') {
        return SmsResponse(
          success: false,
          message: 'পর্যাপ্ত এসএমএস নেই। এসএমএস কিনুন।',
          code: 'INSUFFICIENT_CREDITS',
          balance: (details['balance'] as num?)?.toInt(),
          needed: (details['needed'] as num?)?.toInt(),
        );
      }
      if (e.status == 401) {
        return SmsResponse(
            success: false,
            message: 'আবার লগইন করুন',
            code: 'NOT_AUTHENTICATED');
      }
      return SmsResponse(
        success: false,
        message: 'SMS পাঠানো যায়নি: ${details['error'] ?? e.status}',
        code: 'SERVER_${e.status}',
      );
    } catch (e) {
      debugPrint('send_sms error: $e');
      return SmsResponse(
        success: false,
        message: 'ইন্টারনেট সংযোগ পরীক্ষা করুন',
        code: 'NETWORK_ERROR',
      );
    }
  }

  /// SMS segment math, the same rules the `send_sms` function charges by.
  ///
  /// GSM-7 text: 160 characters in one SMS, 153 per part when longer
  /// (extension characters such as `{}[]~` count twice).
  /// Anything else (Bangla): Unicode, 70 in one SMS, 67 per part.
  static SmsSegmentInfo countSegments(String text) {
    var gsmUnits = 0;
    var isGsm = true;
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      if (_gsmBasic.contains(ch)) {
        gsmUnits += 1;
      } else if (_gsmExtended.contains(ch)) {
        gsmUnits += 2;
      } else {
        isGsm = false;
        break;
      }
    }
    if (isGsm) {
      return SmsSegmentInfo(
        unicode: false,
        units: gsmUnits,
        segments: gsmUnits <= 160 ? 1 : (gsmUnits / 153).ceil(),
      );
    }
    var units = 0;
    for (final rune in text.runes) {
      units += rune > 0xFFFF ? 2 : 1;
    }
    return SmsSegmentInfo(
      unicode: true,
      units: units,
      segments: units <= 70 ? 1 : (units / 67).ceil(),
    );
  }

  static const String _gsmBasic =
      '@£\$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !"#¤%&\'()*+,-./0123456789:;<=>?'
      '¡ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÑÜ§¿abcdefghijklmnopqrstuvwxyzäöñüà';
  static const String _gsmExtended = '^{}\\[~]|€\f';

  /// Build Bengali SMS for due transaction (received/given)
  String _buildDueTransactionMessage({
    required String customerName,
    required double transactionAmount,
    required double currentBalance,
    required String verb,
    String? shopName,
    String? shopPhone,
  }) {
    // Format transaction amount (no decimals for cleaner display)
    final formattedTransaction = NumberFormatter.formatCurrencyInt(transactionAmount);

    // Format current balance
    final absBalance = currentBalance.abs();
    final formattedBalance = NumberFormatter.formatCurrencyInt(absBalance);

    // Determine balance label based on sign
    final balanceLabel = currentBalance > 0
        ? 'পাবেন'       // Shop will receive (receivable)
        : currentBalance < 0
            ? 'জমা আছে'  // Customer has credit (payable)
            : 'ব্যালেন্স'; // Zero balance

    // Build shop identity line
    final shopIdentity = _buildShopIdentity(shopName, shopPhone);

    // Construct message - fixed sender name to "Halkhata" instead of customerName
    final messageParts = [
      '($_brandName) $verb $formattedTransaction টাকা।',
      'মোট $balanceLabel $formattedBalance টাকা।',
      shopIdentity,
    ];

    return messageParts.join('\n');
  }

  /// Build Bengali SMS for due reminder
  String _buildDueReminderMessage({
    required String customerName,
    required double currentBalance,
    String? shopName,
    String? shopPhone,
  }) {
    final absBalance = currentBalance.abs();
    final formattedBalance = NumberFormatter.formatCurrencyInt(absBalance);

    final balanceLabel = currentBalance > 0
        ? 'পাবেন'
        : 'জমা আছে';

    final shopIdentity = _buildShopIdentity(shopName, shopPhone);

    // Fixed sender name to "Halkhata"
    final messageParts = [
      '($_brandName) স্মরণঃ',
      'মোট $balanceLabel $formattedBalance টাকা।',
      shopIdentity,
    ];

    return messageParts.join('\n');
  }

  /// Build Bengali SMS for fully paid due
  String _buildDuePaidMessage({
    required String customerName,
    String? shopName,
    String? shopPhone,
  }) {
    final shopIdentity = _buildShopIdentity(shopName, shopPhone);

    // Fixed sender name to "Halkhata"
    final messageParts = [
      '($_brandName) সম্পূর্ণ পরিশোধ হয়েছে।',
      'ধন্যবাদ!',
      shopIdentity,
    ];

    return messageParts.join('\n');
  }

  /// Build shop identity line for SMS footer
  String _buildShopIdentity(String? shopName, String? shopPhone) {
    final name = shopName?.isNotEmpty == true ? shopName! : _brandName;

    if (shopPhone?.isNotEmpty == true) {
      return '- $name ($shopPhone)';
    } else {
      return '- $name';
    }
  }

  /// Validate Bangladesh phone number
  bool _isValidBangladeshPhone(String phone) {
    // Remove spaces, dashes
    phone = phone.replaceAll(RegExp(r'[\s-]'), '');

    // Check format: 01XXXXXXXXX (11 digits)
    if (phone.length == 11 && phone.startsWith('01')) {
      return true;
    }

    // Check with country code: 8801XXXXXXXXX (13 digits)
    if (phone.length == 13 && phone.startsWith('880')) {
      return true;
    }

    return false;
  }

  /// Format phone number for API (add 88 prefix if needed)
  String _formatPhoneForAPI(String phone) {
    // Remove non-digits
    phone = phone.replaceAll(RegExp(r'\D'), '');

    // Add 88 prefix if missing
    if (phone.startsWith('01')) {
      phone = '88$phone';
    }

    return phone; // Returns 8801XXXXXXXXX
  }

  /// Clean expired OTPs from cache
  void _cleanExpiredOTPs() {
    final now = DateTime.now();
    _otpCache.removeWhere((key, value) => value.expiresAt.isBefore(now));
  }

  /// Get OTP cache size (for debugging)
  int get otpCacheSize => _otpCache.length;

  /// Clear all OTP cache (for testing)
  void clearOtpCache() {
    _otpCache.clear();
    _otpAttempts.clear();
  }
}

/// OTP Entry with expiry
class OtpEntry {
  final String otp;
  final DateTime expiresAt;

  OtpEntry(this.otp, this.expiresAt);
}

/// What the `send_sms` function is sending for.
enum SmsKind { marketing, receipt, due }

/// Shop name and phone for SMS signatures.
class ShopIdentity {
  final String name;
  final String? phone;

  const ShopIdentity({required this.name, this.phone});

  /// `- name (phone)`, or `- name` without a phone.
  String get signature =>
      phone == null || phone!.isEmpty ? '- $name' : '- $name ($phone)';
}

/// One message to one recipient.
class SmsOutgoing {
  final String phone;
  final String? name;
  final String text;

  const SmsOutgoing({required this.phone, required this.text, this.name});

  Map<String, dynamic> toJson() => {
        'phone': phone,
        if (name != null && name!.isNotEmpty) 'name': name,
        'text': text,
      };
}

/// Segment count of one SMS text.
class SmsSegmentInfo {
  /// True when the text needs Unicode (any Bangla character).
  final bool unicode;

  /// Characters as the network counts them.
  final int units;
  final int segments;

  const SmsSegmentInfo({
    required this.unicode,
    required this.units,
    required this.segments,
  });

  /// Characters that fit in one SMS: 160 (GSM) or 70 (Unicode).
  int get singleLimit => unicode ? 70 : 160;

  /// Characters per part once the text is split: 153 or 67.
  int get partLimit => unicode ? 67 : 153;

  /// Limit to show next to the count: one SMS, or all parts so far.
  int get displayLimit => segments <= 1 ? singleLimit : partLimit * segments;
}

/// SMS Response model
class SmsResponse {
  final bool success;
  final String message;
  final String? code;

  /// From the server: recipients sent and failed, segments charged and the
  /// SMS balance after the send.
  final int sent;
  final int failed;
  final int segmentsUsed;
  final int? balance;
  final int? needed;

  SmsResponse({
    required this.success,
    required this.message,
    this.code,
    this.sent = 0,
    this.failed = 0,
    this.segmentsUsed = 0,
    this.balance,
    this.needed,
  });

  factory SmsResponse.fromServer(Map<String, dynamic> data) {
    final sent = (data['sent'] as num?)?.toInt() ?? 0;
    final failed = (data['failed'] as num?)?.toInt() ?? 0;
    final ok = data['success'] == true && sent > 0;
    String? firstError;
    final results = data['results'];
    if (results is List) {
      for (final r in results) {
        if (r is Map && r['status'] != 'sent' && r['error'] != null) {
          firstError = r['error'].toString();
          break;
        }
      }
    }
    return SmsResponse(
      success: ok,
      message: ok
          ? 'SMS পাঠানো হয়েছে'
          : (firstError ?? data['error']?.toString() ?? 'SMS পাঠানো যায়নি'),
      code: ok ? '202' : 'SEND_FAILED',
      sent: sent,
      failed: failed,
      segmentsUsed: (data['segments_used'] as num?)?.toInt() ?? 0,
      balance: (data['balance'] as num?)?.toInt(),
    );
  }

  bool get insufficientCredits => code == 'INSUFFICIENT_CREDITS';

  @override
  String toString() {
    return 'SmsResponse(success: $success, message: $message, code: $code)';
  }
}
