import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_state.dart';
import 'package:clean_ops/features/auth/presentation/models/password_reset_args.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_reset_notice_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class VerifyResetCodeView extends StatefulWidget {
  const VerifyResetCodeView({required this.args, super.key});

  final PasswordResetArgs args;

  @override
  State<VerifyResetCodeView> createState() => _VerifyResetCodeViewState();
}

class _VerifyResetCodeViewState extends State<VerifyResetCodeView> {
  static const _digitCount = 6;
  late final List<TextEditingController> _controllers = List.generate(
    _digitCount,
    (_) => TextEditingController(),
  );
  late final List<FocusNode> _focusNodes = List.generate(
    _digitCount,
    (_) => FocusNode(),
  );

  String get _code => _controllers.map((c) => c.text).join();
  bool get _isComplete => RegExp(r'^\d{6}$').hasMatch(_code);

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String _formatCountdown(int seconds) {
    final m = seconds ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _onDigitChanged(int index, String value) {
    context.read<PasswordResetCubit>().clearMessages();
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= _digitCount) {
      // Full paste: distribute across all boxes.
      for (var i = 0; i < _digitCount; i++) {
        _controllers[i].text = digits[i];
      }
      _focusNodes.last.requestFocus();
      setState(() {});
      return;
    }
    if (digits.length > 1 && index == 0) {
      for (var i = 0; i < _digitCount; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      _focusNodes[digits.length.clamp(0, _digitCount - 1)].requestFocus();
      setState(() {});
      return;
    }

    final single = digits.isEmpty ? '' : digits.substring(digits.length - 1);
    _controllers[index].text = single;
    _controllers[index].selection = TextSelection.collapsed(
      offset: single.length,
    );

    if (single.isNotEmpty && index < _digitCount - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (single.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  String _friendlyError(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\s*or reset token\s*', caseSensitive: false), ' ');
    final trimmed = cleaned.trim();
    if (trimmed.isEmpty) return 'The verification code is invalid or expired.';
    return trimmed.endsWith('.') ? trimmed : '$trimmed.';
  }

  Future<void> _verify(String email) async {
    FocusScope.of(context).unfocus();
    if (!_isComplete) return;

    final token = await context.read<PasswordResetCubit>().verifyCode(
      email: email,
      code: _code,
    );
    if (!mounted || token == null) return;

    context.push(
      '/auth/reset-password',
      extra: PasswordResetArgs(email: email, resetToken: token),
    );
  }

  Future<void> _sendNewCode(String email) async {
    final ok = await context.read<PasswordResetCubit>().requestResetCode(email);
    if (!mounted || !ok) return;
    for (final c in _controllers) {
      c.clear();
    }
    _focusNodes.first.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final email = state.email.isNotEmpty ? state.email : widget.args.email;
        final isExpired =
            state.errorMessage?.toLowerCase().contains('expired') ?? false;

        return AuthGradientShell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: AuthBackButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('/auth/forgot-password', extra: email),
                ),
              ),
              SizedBox(height: context.gap(16)),
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: const BoxDecoration(
                    color: AppColors.sky,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pin_outlined,
                    size: 40,
                    color: AppColors.navy,
                  ),
                ),
              ),
              SizedBox(height: context.gap(20)),
              AuthPageHeading(
                title: 'Verify Reset Code',
                subtitle: email.isEmpty
                    ? 'Enter the 6-digit code sent to your email.'
                    : 'Enter the 6-digit code sent to $email.',
                compact: true,
              ),
              if (state.errorMessage != null) ...[
                SizedBox(height: context.gap(16)),
                PasswordResetNoticeBanner(
                  message: _friendlyError(state.errorMessage!),
                  isWarning: state.isRateLimited || isExpired,
                ),
              ] else if (state.infoMessage != null &&
                  state.infoMessage!.isNotEmpty) ...[
                SizedBox(height: context.gap(16)),
                PasswordResetNoticeBanner(
                  message: state.infoMessage!,
                  isInfo: true,
                ),
              ],
              SizedBox(height: context.gap(26)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(_digitCount, (index) {
                  return SizedBox(
                    width: 48,
                    height: 58,
                    child: TextFormField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      enabled: !state.isLoading,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      textInputAction: index == _digitCount - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(_digitCount),
                      ],
                      style: TextStyle(
                        color: isExpired
                            ? AppColors.muted
                            : AppColors.navyDeep,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                      onChanged: (value) => _onDigitChanged(index, value),
                      onFieldSubmitted: (_) {
                        if (index == _digitCount - 1 && _isComplete) {
                          _verify(email);
                        }
                      },
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: AppColors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: state.isInvalidCode && !isExpired
                                ? AppColors.error
                                : (isExpired
                                      ? AppColors.amberStroke
                                      : AppColors.border),
                            width: state.isInvalidCode || isExpired ? 1.5 : 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.orange,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              SizedBox(height: context.gap(24)),
              PrimaryButton(
                label: isExpired ? 'Send New Code' : 'Verify Code',
                loadingLabel: isExpired ? 'Sending...' : 'Verifying...',
                isLoading: state.isLoading,
                onPressed: state.isLoading
                    ? null
                    : (isExpired
                          ? (state.canResend && email.isNotEmpty
                                ? () => _sendNewCode(email)
                                : null)
                          : (_isComplete ? () => _verify(email) : null)),
              ),
              SizedBox(height: context.gap(14)),
              TextButton(
                onPressed: state.canResend && email.isNotEmpty
                    ? () => _sendNewCode(email)
                    : null,
                child: Text(
                  state.resendCooldownSeconds > 0
                      ? 'Resend code in ${_formatCountdown(state.resendCooldownSeconds)}'
                      : 'Resend code',
                  style: AppTextStyles.secondaryButton.copyWith(
                    fontSize: 14,
                    color: state.canResend
                        ? AppColors.orangeText
                        : AppColors.muted,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    context.go('/auth/forgot-password', extra: email),
                child: const Text(
                  'Use a different email',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
