import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../widgets/onboarding_scaffold.dart';
import '../../legal/services/legal_service.dart';

class OtpPage extends ConsumerStatefulWidget {
  final String phone;
  const OtpPage({super.key, required this.phone});

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());

  // ── Debounce & cooldown guards ──────────────────────────────
  bool _isVerifying = false; // Prevents double-tap on Verify button
  bool _isResending = false; // Prevents spamming Resend
  int _resendCooldown = 0; // Seconds remaining until Resend is enabled
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _startResendCooldown(); // Start 30s cooldown on page load
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    _cooldownTimer?.cancel();
    super.dispose();
  }

  String get _otp => _controllers.map((c) => c.text).join();

  // ── Resend cooldown logic ───────────────────────────────────
  void _startResendCooldown() {
    _resendCooldown = 30;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendCooldown--;
        if (_resendCooldown <= 0) timer.cancel();
      });
    });
  }

  Future<void> _resendOtp() async {
    if (_isResending || _resendCooldown > 0) return;
    setState(() => _isResending = true);
    try {
      await ref.read(authNotifierProvider.notifier).sendOtp(widget.phone);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('OTP resent successfully'),
            backgroundColor: AppColors.successGreen,
          ),
        );
        _startResendCooldown();
      }
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  // ── OTP verification with debounce guard ────────────────────
  Future<void> _verify() async {
    if (_otp.length < 6) return;
    if (_isVerifying)
      return; // ← Prevents double-call from auto-submit + button tap

    setState(() => _isVerifying = true);
    try {
      final user = await ref
          .read(authNotifierProvider.notifier)
          .verifyOtp(phone: widget.phone, otp: _otp);

      if (!mounted) return;
      final authState = ref.read(authNotifierProvider);

      if (authState.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authState.error.toString()),
            backgroundColor: AppColors.errorRed,
          ),
        );
      } else if (user != null) {
        // Record affirmative consent for active terms & privacy policy upon first claim/login
        ref.read(legalServiceProvider).recordConsent('terms', '1.0');
        ref.read(legalServiceProvider).recordConsent('privacy', '1.0');

        // Invalidate auth state so the router re-evaluates.
        // GoRouter's redirect will decide where to send us:
        //   - /complete-profile  (if fullName is null or empty)
        //   - /home              (if profile is already complete)
        ref.invalidate(authStateProvider);
        // Do NOT manually context.go('/home') — let the router handle it.
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  void _onChanged(String value, int index) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      // User pasted multiple digits (e.g. from SMS autofill or clipboard)
      for (int i = 0; i < digits.length && (index + i) < 6; i++) {
        _controllers[index + i].text = digits[i];
      }
      final targetIndex = (index + digits.length - 1).clamp(0, 5);
      _focusNodes[targetIndex].requestFocus();
      if (_otp.length == 6) _verify();
      return;
    }

    if (value.length == 1 && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    // Auto-submit when all 6 digits are entered
    if (_otp.length == 6) _verify();
  }

  @override
  Widget build(BuildContext context) {
    // Show loading spinner from either the provider state OR our local guard
    final providerLoading = ref.watch(authNotifierProvider).isLoading;
    final isLoading = providerLoading || _isVerifying;

    return OnboardingScaffold(
      title: 'Verify your number',
      description: 'Enter the six-digit code sent to ${widget.phone}.',
      icon: Icons.sms_outlined,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/login');
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (int i = 0; i < 6; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _OtpBox(
                    controller: _controllers[i],
                    focusNode: _focusNodes[i],
                    onChanged: (value) => _onChanged(value, i),
                    digit: i + 1,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          OnboardingButton(
            label: 'Verify & Continue',
            onPressed: _verify,
            busy: isLoading,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: (_resendCooldown > 0 || _isResending || isLoading)
                  ? null
                  : _resendOtp,
              child: Text(
                _resendCooldown > 0
                    ? 'Resend code in ${_resendCooldown}s'
                    : (_isResending ? 'Sending code?' : 'Resend code'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpBox extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final int digit;

  const _OtpBox({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.digit,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Semantics(
        label: 'Digit $digit of 6',
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: onChanged,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.softBluePill,
            contentPadding: EdgeInsets.zero,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.borderLight),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primaryBlue,
                width: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
