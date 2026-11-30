import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../widgets/onboarding_scaffold.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => context.push('/terms');
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => context.push('/privacy');
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool _isSending = false;

  Future<void> _sendOtp() async {
    if (_isSending) return; // ← Debounce guard
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSending = true);
    final phone = '+91${_phoneController.text.trim()}';
    try {
      await ref.read(authNotifierProvider.notifier).sendOtp(phone);
      final authState = ref.read(authNotifierProvider);
      if (!mounted) return;
      if (authState.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authState.error.toString()),
            backgroundColor: AppColors.errorRed,
          ),
        );
      } else {
        context.push(
          Uri(path: '/otp', queryParameters: {'phone': phone}).toString(),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authNotifierProvider).isLoading || _isSending;

    return OnboardingScaffold(
      title: 'Welcome to One blue',
      description: 'Tag trees, join local drives, and see your impact grow.',
      icon: Icons.park_outlined,
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onFieldSubmitted: (_) {
                  if (!isLoading) _sendOtp();
                },
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  hintText: '10-digit number',
                  prefixText: '+91  ',
                ),
                validator: (value) => value?.length == 10
                    ? null
                    : 'Enter a valid 10-digit mobile number',
              ),
              const SizedBox(height: 10),
              const Text(
                'We?ll send a six-digit sign-in code by SMS.',
                style: TextStyle(color: AppColors.textMedium),
              ),
              const SizedBox(height: 18),
              OnboardingButton(
                label: 'Send code',
                onPressed: _sendOtp,
                busy: isLoading,
              ),
            ],
          ),
        ),
      ),
      footer: Text.rich(
        TextSpan(
          text: 'By continuing, you agree to our ',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.textMedium),
          children: [
            TextSpan(
              text: 'Terms',
              recognizer: _termsRecognizer,
              style: const TextStyle(
                color: AppColors.primaryBlue,
                decoration: TextDecoration.underline,
              ),
            ),
            const TextSpan(text: ' and '),
            TextSpan(
              text: 'Privacy Policy',
              recognizer: _privacyRecognizer,
              style: const TextStyle(
                color: AppColors.primaryBlue,
                decoration: TextDecoration.underline,
              ),
            ),
            const TextSpan(text: '.'),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
