import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:wavezly/app/app_theme.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/features/auth/models/auth_flow_type.dart';
import 'package:wavezly/features/auth/screens/otp_verification_screen.dart';
import 'package:wavezly/features/auth/widgets/helpline_button.dart';
import 'package:wavezly/features/auth/widgets/primary_button.dart';
import 'package:wavezly/features/onboarding/widgets/pin_input_row.dart';
import 'package:wavezly/screens/main_navigation.dart';
import 'package:wavezly/services/app_lock_service.dart';
import 'package:wavezly/services/auth_service.dart';
import 'package:wavezly/services/sms_service.dart';
import 'package:wavezly/utils/color_palette.dart';
import 'package:wavezly/utils/security_helpers.dart';

/// PIN Verification Screen for Existing Users
///
/// Displayed after OTP verification for users who have completed onboarding.
/// Verifies user-entered PIN against stored hash in user_security table.
///
/// Features:
/// - 5-digit PIN entry using PinInputRow widget
/// - SHA-256 hash verification via SecurityHelpers
/// - Max 5 attempts before forced logout
/// - Error messages in Bengali
/// - Helpline support button
class PinVerificationScreen extends StatefulWidget {
  final String phoneNumber;

  /// এ্যাপ লক mode: shown over the running app, checks the PIN against the
  /// locally cached hash (works offline) and pops with `true` on success.
  final bool lockMode;

  /// Lock mode only: allow backing out (used to confirm the PIN before
  /// turning the lock on). The real lock is never cancellable.
  final bool cancellable;

  const PinVerificationScreen({
    super.key,
    required this.phoneNumber,
  })  : lockMode = false,
        cancellable = false;

  const PinVerificationScreen.appLock({super.key, this.cancellable = false})
      : phoneNumber = '',
        lockMode = true;

  @override
  State<PinVerificationScreen> createState() => _PinVerificationScreenState();
}

class _PinVerificationScreenState extends State<PinVerificationScreen> {
  String _pin = '';
  bool _isLoading = false;
  String? _errorMessage;
  int _attemptCount = 0;
  static const maxAttempts = 5;
  bool _hasError = false;
  final SmsService _smsService = SmsService();

  bool get _isFormValid => _pin.length == 5;

  void _handlePinChange(String pin) {
    setState(() {
      _pin = pin;
      _hasError = false;
      _errorMessage = null;
    });
  }

  void _handlePinComplete(String pin) {
    // Auto-submit when PIN is complete
    if (pin.length == 5) {
      _verifyPin();
    }
  }

  Future<void> _verifyPin() async {
    if (!_isFormValid) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = null;
    });

    try {
      if (widget.lockMode) {
        await _verifyLockPin();
        return;
      }

      // Check if user is already authenticated (e.g., from OTP flow)
      final currentUser = SupabaseConfig.client.auth.currentUser;

      if (currentUser != null) {
        // AUTHENTICATED USER PATH (from OTP verification or after forgot PIN)
        await _verifyPinWithAuth(currentUser);
      } else {
        // UNAUTHENTICATED USER PATH (existing user from login screen)
        await _verifyPinWithoutAuth();
      }
    } catch (e) {
      debugPrint('PIN verification error: $e');
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'পিন যাচাই করতে সমস্যা হয়েছে। আবার চেষ্টা করুন';
      });
    }
  }

  /// Verify PIN for authenticated users (OTP flow)
  Future<void> _verifyPinWithAuth(user) async {
    // Get stored PIN hash from user_security table
    final response = await SupabaseConfig.client
        .from('user_security')
        .select('pin_hash')
        .eq('user_id', user.id)
        .maybeSingle();

    if (response == null) {
      // PIN not set (edge case - shouldn't happen for completed onboarding)
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'পিন সেটআপ সম্পূর্ণ হয়নি। পুনরায় সাইন ইন করুন';
      });

      await Future.delayed(const Duration(seconds: 2));
      await _logoutAndReturnToLogin();
      return;
    }

    final storedHash = response['pin_hash'] as String;

    // Verify PIN using SecurityHelpers
    if (SecurityHelpers.verifyPin(_pin, storedHash)) {
      // Cache the hash so the app lock can verify offline later.
      await AppLockService.instance.cachePinHash(storedHash);
      AppLockService.instance.markUnlocked();
      // Success - navigate to main app
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
      }
    } else {
      _handleFailedAttempt();
    }
  }

  /// Verify PIN for unauthenticated users (login screen flow)
  Future<void> _verifyPinWithoutAuth() async {
    // Hash the entered PIN
    final inputPinHash = SecurityHelpers.hashPin(_pin);

    // Call RPC function to verify PIN by phone number
    final result = await SupabaseConfig.client
        .rpc('verify_pin_by_phone', params: {
      'phone_number': widget.phoneNumber,
      'input_pin_hash': inputPinHash,
    });

    if (result == null) {
      throw Exception('Empty response from verify_pin_by_phone');
    }

    final success = result['success'] == true;

    if (success) {
      // PIN verified! Now sign in the user
      final userEmail = result['email'] as String;

      // Generate password for sign-in (same logic as during signup)
      final password = '${widget.phoneNumber}${DateTime.now().millisecondsSinceEpoch}';

      // Reset password to new value
      final resetResult = await SupabaseConfig.client
          .rpc('reset_user_password_by_phone', params: {
        'user_phone': widget.phoneNumber,
        'new_password': password,
      });

      if (resetResult == null || resetResult['success'] != true) {
        throw Exception('Password reset failed');
      }

      // Sign in with new password
      await SupabaseConfig.client.auth.signInWithPassword(
        email: userEmail,
        password: password,
      );

      debugPrint('✅ User signed in after PIN verification');
      await AppLockService.instance.cachePinHash(inputPinHash);
      AppLockService.instance.markUnlocked();

      // Navigate to main app
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigation()),
          (route) => false,
        );
      }
    } else {
      // PIN verification failed
      _handleFailedAttempt();
    }
  }

  /// App lock: verify against the cached hash, then reveal the app.
  Future<void> _verifyLockPin() async {
    final ok = await AppLockService.instance.verifyPin(_pin);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    if (await AppLockService.instance.cachedPinHash() == null) {
      // No hash on the device and the server is unreachable.
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage =
            'পিন যাচাই করা যায়নি। ইন্টারনেট সংযোগ দিয়ে আবার চেষ্টা করুন';
        _pin = '';
      });
      return;
    }
    _handleFailedAttempt();
  }

  /// Handle failed PIN attempt
  void _handleFailedAttempt() {
    _attemptCount++;

    if (_attemptCount >= maxAttempts) {
      // Max attempts reached - logout and return to login
      Fluttertoast.showToast(
        msg: 'অনেকবার ভুল পিন। আবার লগইন করুন',
        toastLength: Toast.LENGTH_LONG,
        backgroundColor: ColorPalette.red500,
        textColor: Colors.white,
      );

      Future.delayed(const Duration(seconds: 1), _logoutAndReturnToLogin);
    } else {
      // Show error, allow retry
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage =
            'ভুল পিন। আবার চেষ্টা করুন (${maxAttempts - _attemptCount} বার বাকি)';
        _pin = ''; // Clear PIN for retry
      });
    }
  }

  Future<void> _logoutAndReturnToLogin() async {
    try {
      if (widget.lockMode) {
        // Full logout: also forgets the shop and the lock session.
        await AuthService().signOut();
      } else {
        await SupabaseConfig.client.auth.signOut();
      }
    } catch (e) {
      debugPrint('Logout error: $e');
    }

    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    }
  }

  void _handleBack() {
    if (widget.lockMode) {
      Navigator.of(context).pop(false);
      return;
    }
    // Return to login screen
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  void _handleHelpline() {
    Fluttertoast.showToast(
      msg: 'হেল্পলাইন: ০১৭১২-৩৪৫৬৭৮',
      toastLength: Toast.LENGTH_SHORT,
    );
  }

  Future<void> _handleForgotPin() async {
    if (widget.lockMode) {
      // Resetting the PIN goes through login again.
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('পিন ভুলে গেছেন?'),
          content: const Text(
            'লগ আউট করে আবার লগইন করুন। লগইনের সময় পিন রিসেট করতে পারবেন।',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('না'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('লগ আউট'),
            ),
          ],
        ),
      );
      if (confirmed == true) await _logoutAndReturnToLogin();
      return;
    }

    // Generate and send OTP
    final otp = _smsService.generateOTP();
    final response = await _smsService.sendOTP(widget.phoneNumber, otp);

    if (!response.success) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: response.message,
          backgroundColor: ColorPalette.mandy,
        );
      }
      return;
    }

    // Navigate to OTP verification in forgot-pin flow
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            phoneNumber: widget.phoneNumber,
            flowType: AppAuthFlowType.forgotPin,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // The lock screen cannot be dismissed with the back button.
    return PopScope(
      canPop: !widget.lockMode || widget.cancellable,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = AppTheme.isTablet(constraints.maxWidth);

            return GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              behavior: HitTestBehavior.opaque,
              child: Container(
                decoration: BoxDecoration(
                  color: isTablet ? AppTheme.backgroundGray : const Color(0xFFF8F9FA),
                ),
                child: Center(
                  child: Container(
                    constraints: isTablet
                        ? const BoxConstraints(maxWidth: 420)
                        : null,
                    decoration: isTablet
                        ? BoxDecoration(
                            color: const Color(0xFFF8F9FA),
                            borderRadius: BorderRadius.circular(48),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 40,
                                spreadRadius: 0,
                              ),
                            ],
                          )
                        : null,
                    child: Column(
                      children: [
                        // Header section
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Back button + Helpline
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  if (widget.lockMode && !widget.cancellable)
                                    const SizedBox(width: 40, height: 40)
                                  else
                                    _buildBackButton(),
                                  HelplineButton(
                                    onTap: _handleHelpline,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              // Title
                              if (widget.lockMode) ...[
                                const Icon(
                                  Icons.lock_outline_rounded,
                                  size: 40,
                                  color: ColorPalette.gray700,
                                ),
                                const SizedBox(height: 12),
                              ],
                              Text(
                                widget.lockMode
                                    ? 'অ্যাপ লক করা আছে। ৫ ডিজিটের PIN দিয়ে আনলক করুন'
                                    : 'আপনার ৫ ডিজিটের PIN দিয়ে দোকানে প্রবেশ করুন',
                                style: AppTheme.titleBold.copyWith(
                                  fontSize: 20, // text-xl on mobile
                                  height: 1.375, // leading-snug
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32), // mb-8 from title
                        // Form section
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // PIN input label
                                const Text(
                                  'পিন নাম্বার দিন',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontFamily: 'Hind Siliguri',
                                    color: Color(0xFF6B7280), // gray-500
                                    fontWeight: FontWeight.w500, // medium
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // PIN input
                                PinInputRow(
                                  key: ValueKey(_attemptCount), // Reset on new attempt
                                  onChanged: _handlePinChange,
                                  onCompleted: _handlePinComplete,
                                  hasError: _hasError,
                                ),
                                // Error message
                                if (_errorMessage != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      _errorMessage!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontFamily: 'Hind Siliguri',
                                        color: ColorPalette.red500,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                // Forgot PIN link
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _handleForgotPin,
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 0),
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      'পিন ভুলে গেছেন?',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontFamily: 'Hind Siliguri',
                                        color: Color(0xFFDC2626), // error-light
                                        fontWeight: FontWeight.w500,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Bottom CTA button
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: PrimaryButton(
                            text: widget.lockMode ? 'আনলক' : 'সাইন ইন',
                            enabled: _isFormValid && !_isLoading,
                            isLoading: _isLoading,
                            onPressed: _isFormValid && !_isLoading
                                ? _verifyPin
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return GestureDetector(
      onTap: _handleBack,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFFFC838), // Primary yellow #FFC838
          shape: BoxShape.circle, // Perfect circle
          boxShadow: [
            BoxShadow(
              offset: const Offset(0, 2),
              blurRadius: 4,
              color: Colors.black.withOpacity(0.1),
            ),
          ],
        ),
        child: const Center(
          child: Icon(
            Icons.arrow_back,
            color: Colors.black,
            size: 24, // Updated size from 20 to 24
          ),
        ),
      ),
    );
  }
}
