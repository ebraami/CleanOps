
import 'dart:async';

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_screen_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/invite_code_field.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/invite_code_status.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_password_fields.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_personal_info_form.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_role_selector.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_signup_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_signup_error_banner.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/staff_signup/staff_signup_header.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class StaffSignupRequest {
  const StaffSignupRequest({
    required this.inviteCode,
    required this.targetRole,
    required this.fullName,
    required this.email,
    required this.password,
    this.phone,
  });

  final String inviteCode;
  final String targetRole;
  final String fullName;
  final String email;
  final String password;
  final String? phone;
}

enum StaffSignupResultStatus {
  created,
  capacityExceeded,
  failed,
}

class StaffSignupResult {
  const StaffSignupResult({
    required this.status,
    this.message,
  });

  final StaffSignupResultStatus status;
  final String? message;
}

typedef InviteCodeValidator = Future<InviteCodeStatus> Function(String code);

typedef StaffRegistrar =
    Future<StaffSignupResult> Function(StaffSignupRequest request);

class StaffSignupView extends StatefulWidget {
  const StaffSignupView({
    this.onValidateInviteCode,
    this.onRegister,
    super.key,
  });

  final InviteCodeValidator? onValidateInviteCode;
  final StaffRegistrar? onRegister;

  @override
  State<StaffSignupView> createState() => _StaffSignupViewState();
}

class _StaffSignupViewState extends State<StaffSignupView> {
  final _formKey = GlobalKey<FormState>();

  final _inviteCodeController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  Timer? _debounce;

  String _selectedRole = 'OPERATIONS_MANAGER';

  InviteCodeStatus _inviteStatus = InviteCodeStatus.idle;

  String? _errorMessage;
  bool _isWarning = false;
  bool _isLoading = false;

  // Step 2 becomes enabled only after successful invite code validation.
  bool get _isInviteCodeValid =>
      _inviteStatus == InviteCodeStatus.valid;

  @override
  void initState() {
    super.initState();

    _nameController.addListener(_refresh);
    _emailController.addListener(_refresh);
    _passwordController.addListener(_refresh);
    _confirmPasswordController.addListener(_refresh);
    _phoneController.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();

    _inviteCodeController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  void _onInviteCodeChanged(String value) {
    final normalized = value
        .replaceAll(RegExp(r'\s+'), '')
        .toUpperCase();

    if (_inviteCodeController.text != normalized) {
      _inviteCodeController.value = TextEditingValue(
        text: normalized,
        selection: TextSelection.collapsed(
          offset: normalized.length,
        ),
      );
    }

    _debounce?.cancel();

    setState(() {
      // Immediately disable Step 2 whenever the code changes.
      _inviteStatus = InviteCodeStatus.idle;
      _errorMessage = null;
      _isWarning = false;
    });

    if (normalized.length < 4 || normalized.length > 32) {
      return;
    }

    _debounce = Timer(
      const Duration(milliseconds: 450),
      () => _validateInviteCode(normalized),
    );
  }

  Future<void> _validateInviteCode(String code) async {
    if (widget.onValidateInviteCode == null) {
      if (!mounted) return;

      // Local UI preview mode until integration injects GET /auth/invite-code/validate.
      final previewStatus = switch (code) {
        'INVALID' || 'BADCODE' => InviteCodeStatus.invalid,
        'FULL' || 'FULLCODE' => InviteCodeStatus.capacityFull,
        'RATE429' => InviteCodeStatus.rateLimited,
        _ => InviteCodeStatus.valid,
      };
      setState(() {
        _inviteStatus = previewStatus;
      });
      return;
    }

    setState(() {
      _inviteStatus = InviteCodeStatus.checking;
    });

    try {
      final result = await widget.onValidateInviteCode!(code);

      if (!mounted || _inviteCodeController.text != code) {
        return;
      }

      setState(() {
        _inviteStatus = result;
      });
    } catch (_) {
      if (!mounted || _inviteCodeController.text != code) {
        return;
      }

      setState(() {
        _inviteStatus = InviteCodeStatus.unavailable;
      });
    }
  }

  bool get _canSubmit {
    return !_isLoading &&
        _isInviteCodeValid &&
        Validators.fullName(_nameController.text) == null &&
        Validators.email(_emailController.text) == null &&
        Validators.optionalPhone(_phoneController.text) == null &&
        Validators.password(_passwordController.text) == null &&
        Validators.matchesPassword(
              _confirmPasswordController.text,
              _passwordController.text,
            ) ==
            null;
  }

  Future<void> _submit() async {
    if (!_isInviteCodeValid) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final request = StaffSignupRequest(
        inviteCode: _inviteCodeController.text.trim(),
        targetRole: _selectedRole,
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
      );

      final result = widget.onRegister != null
          ? await widget.onRegister!(request)
          : StaffSignupResult(
              status: request.inviteCode.endsWith('409')
                  ? StaffSignupResultStatus.capacityExceeded
                  : StaffSignupResultStatus.created,
            );

      if (!mounted) return;

      switch (result.status) {
        case StaffSignupResultStatus.created:
          context.go(AppRouter.kPendingStaffView);
          return;

        case StaffSignupResultStatus.capacityExceeded:
          setState(() {
            _errorMessage = result.message ??
                'The selected role has reached its capacity. '
                    'Try another invite code or role.';
            _isWarning = true;
          });
          break;

        case StaffSignupResultStatus.failed:
          setState(() {
            _errorMessage =
                result.message ?? 'Registration failed. Please try again.';
            _isWarning = false;
          });
          break;
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Something went wrong. Please try again.';
        _isWarning = false;
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _tryAnotherCode() {
    _debounce?.cancel();

    setState(() {
      _inviteCodeController.clear();
      _inviteStatus = InviteCodeStatus.idle;
      _selectedRole = 'OPERATIONS_MANAGER';
      _errorMessage = null;
      _isWarning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenShell(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AuthBackButton(
                  onPressed: () => context.pop(),
                ),
                const Spacer(),
                const Text(
                  'Staff Registration',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 48),
              ],
            ),

            const SizedBox(height: 25),

            const StaffSignupHeader(),

            const SizedBox(height: 28),

            // Step 1: Invite code is available from the beginning.
            InviteCodeField(
              controller: _inviteCodeController,
              onChanged: _onInviteCodeChanged,
              enabled: !_isLoading,
            ),

            InviteCodeStatusView(
              status: _inviteStatus,
            ),

            const SizedBox(height: 25),

            // Step 2: Role selection stays visible but disabled
            // until the invite code is valid.
            StaffRoleSelector(
              selectedRole: _selectedRole,
              enabled: _isInviteCodeValid,
              onChanged: (role) {
                setState(() {
                  _selectedRole = role;
                  _errorMessage = null;
                });
              },
            ),

            const SizedBox(height: 25),

            // Personal information fields.
            StaffPersonalInfoForm(
              nameController: _nameController,
              emailController: _emailController,
              phoneController: _phoneController,
              enabled: _isInviteCodeValid,
            ),

            const SizedBox(height: 25),

            // Password fields.
            StaffPasswordFields(
              passwordController: _passwordController,
              confirmPasswordController: _confirmPasswordController,
              enabled: _isInviteCodeValid,
            ),

            const SizedBox(height: 20),

            StaffSignupErrorBanner(
              message: _errorMessage,
              isWarning: _isWarning,
            ),

            if (_isWarning) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: _tryAnotherCode,
                child: const Text('Try another invite code'),
              ),
            ],

            const SizedBox(height: 22),

            // Submit is enabled only when the invite code is valid
            // and all required fields pass validation.
            StaffSignupButton(
              onPressed: _isInviteCodeValid && _canSubmit
                  ? _submit
                  : null,
              isLoading: _isLoading,
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
