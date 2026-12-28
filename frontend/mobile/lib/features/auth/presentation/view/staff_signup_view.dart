import 'dart:async';
import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_state.dart';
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
import 'package:flutter_bloc/flutter_bloc.dart';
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

enum StaffSignupResultStatus { created, capacityExceeded, failed }

class StaffSignupResult {
  const StaffSignupResult({required this.status, this.message});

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
  final _confirmFieldKey = GlobalKey<FormFieldState<String>>();

  final _inviteCodeController = TextEditingController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  Timer? _debounce;

  String _selectedRole = 'OPERATIONS_MANAGER';

  InviteCodeStatus _inviteStatus = InviteCodeStatus.idle;
  String? _inviteStatusMessage;
  String? _validatedCompanyName;
  int? _remainingOpsManagers;
  int? _remainingTeamMembers;

  String? _errorMessage;
  bool _isWarning = false;
  bool _showTryAnotherCode = false;
  bool _isLoading = false;

  bool get _isInviteCodeValid => _inviteStatus == InviteCodeStatus.valid;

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
        .replaceAll(RegExp(r'[^A-Za-z0-9-]'), '')
        .toUpperCase();

    if (_inviteCodeController.text != normalized) {
      final selOffset = _inviteCodeController.selection.baseOffset.clamp(
        0,
        normalized.length,
      );
      _inviteCodeController.value = TextEditingValue(
        text: normalized,
        selection: TextSelection.collapsed(offset: selOffset),
      );
    }

    _debounce?.cancel();

    setState(() {
      _inviteStatus = InviteCodeStatus.idle;
      _inviteStatusMessage = null;
      _validatedCompanyName = null;
      _remainingOpsManagers = null;
      _remainingTeamMembers = null;
      _errorMessage = null;
      _isWarning = false;
      _showTryAnotherCode = false;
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
    if (!mounted) return;

    setState(() {
      _inviteStatus = InviteCodeStatus.checking;
      _inviteStatusMessage = null;
    });

    try {
      final result = widget.onValidateInviteCode != null
          ? await widget.onValidateInviteCode!(code)
          : await _validateUsingCubit(code);

      if (!mounted || _inviteCodeController.text != code) {
        return;
      }

      final cubitState = widget.onValidateInviteCode == null
          ? context.read<StaffAuthCubit>().state
          : null;
      final resp = cubitState?.inviteCodeResponse;
      final opsLeft = result == InviteCodeStatus.valid ? resp?.remainingOpsManagers : null;
      final teamLeft = result == InviteCodeStatus.valid ? resp?.remainingTeamMembers : null;

      setState(() {
        _inviteStatus = result;
        _validatedCompanyName =
            result == InviteCodeStatus.valid ? resp?.companyName : null;
        _remainingOpsManagers = opsLeft;
        _remainingTeamMembers = teamLeft;
        _inviteStatusMessage = result == InviteCodeStatus.valid
            ? null
            : cubitState?.errorMessage;
        if (_selectedRole == 'OPERATIONS_MANAGER' &&
            opsLeft != null &&
            opsLeft <= 0 &&
            (teamLeft == null || teamLeft > 0)) {
          _selectedRole = 'TEAM_MEMBER';
        } else if (_selectedRole == 'TEAM_MEMBER' &&
            teamLeft != null &&
            teamLeft <= 0 &&
            (opsLeft == null || opsLeft > 0)) {
          _selectedRole = 'OPERATIONS_MANAGER';
        }
      });
    } catch (_) {
      if (!mounted || _inviteCodeController.text != code) {
        return;
      }

      setState(() {
        _inviteStatus = InviteCodeStatus.unavailable;
        _inviteStatusMessage = null;
      });
    }
  }

  Future<InviteCodeStatus> _validateUsingCubit(String code) async {
    final cubit = context.read<StaffAuthCubit>();

    await cubit.validateInviteCode(code);

    final state = cubit.state;

    if (state.status == StaffAuthStatus.success) {
      final response = state.inviteCodeResponse;
      final opsLeft = response?.remainingOpsManagers;
      final teamLeft = response?.remainingTeamMembers;
      final hasCapacity =
          opsLeft == null ||
          teamLeft == null ||
          opsLeft > 0 ||
          teamLeft > 0;

      if (response?.valid == true) {
        return hasCapacity
            ? InviteCodeStatus.valid
            : InviteCodeStatus.capacityFull;
      }

      return hasCapacity
          ? InviteCodeStatus.invalid
          : InviteCodeStatus.capacityFull;
    }

    final errorCode = state.inviteErrorCode;
    final statusCode = state.inviteStatusCode;

    if (errorCode == 'RATE_LIMIT_EXCEEDED' || statusCode == 429) {
      return InviteCodeStatus.rateLimited;
    }

    if (errorCode == 'CAPACITY_EXCEEDED' || statusCode == 409) {
      return InviteCodeStatus.capacityFull;
    }

    if (errorCode == 'INVALID_INVITE_CODE' ||
        statusCode == 404 ||
        statusCode == 400) {
      return InviteCodeStatus.invalid;
    }

    return InviteCodeStatus.unavailable;
  }

  Future<StaffSignupResult> _registerUsingCubit(
    StaffSignupRequest request,
  ) async {
    final cubit = context.read<StaffAuthCubit>();

    // Check the available capacity returned by the backend.
    final validation = cubit.state.inviteCodeResponse;

    if (validation != null) {
      final remainingCapacity = request.targetRole == 'OPERATIONS_MANAGER'
          ? validation.remainingOpsManagers
          : validation.remainingTeamMembers;

      if (remainingCapacity != null && remainingCapacity <= 0) {
        return const StaffSignupResult(
          status: StaffSignupResultStatus.capacityExceeded,
          message: 'The selected role has reached its capacity.',
        );
      }
    }

    final registerRequest = StaffRegisterRequestModel(
      inviteCode: request.inviteCode,
      targetRole: request.targetRole,
      fullName: request.fullName,
      email: request.email,
      password: request.password,
      phone: request.phone,
    );

    await cubit.registerStaff(registerRequest);

    final state = cubit.state;

    if (state.registerStatus == StaffAuthStatus.success) {
      final response = state.registerResponse;

      if (response == null) {
        return const StaffSignupResult(
          status: StaffSignupResultStatus.failed,
          message: 'Invalid registration response. Please try again.',
        );
      }

      if (response.user.role != request.targetRole) {
        return const StaffSignupResult(
          status: StaffSignupResultStatus.failed,
          message: 'The registered account role does not match your selection.',
        );
      }

      if (response.user.accountStatus != 'PENDING_APPROVAL') {
        return const StaffSignupResult(
          status: StaffSignupResultStatus.failed,
          message: 'Unexpected account status. Please contact support.',
        );
      }

      return const StaffSignupResult(status: StaffSignupResultStatus.created);
    }

    if (state.registerErrorCode == 'CAPACITY_EXCEEDED') {
      return StaffSignupResult(
        status: StaffSignupResultStatus.capacityExceeded,
        message:
            state.registerErrorMessage ??
            'The selected role has reached its capacity.',
      );
    }

    return StaffSignupResult(
      status: StaffSignupResultStatus.failed,
      message:
          state.registerErrorMessage ??
          'Registration failed. Please try again.',
    );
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
          : await _registerUsingCubit(request);

      if (!mounted) return;

      switch (result.status) {
        case StaffSignupResultStatus.created:
          AppRouter.setCachedHasToken(true);
          context.go(AppRouter.kPendingStaffView);
          return;

        case StaffSignupResultStatus.capacityExceeded:
          setState(() {
            _errorMessage =
                'Capacity exceeded — No free slot is left for this role. Your request was not added.';
            _isWarning = false;
            _showTryAnotherCode = true;
          });
          break;

        case StaffSignupResultStatus.failed:
          setState(() {
            _errorMessage =
                result.message ?? 'Registration failed. Please try again.';
            _isWarning = false;
            _showTryAnotherCode = false;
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

    try {
      context.read<StaffAuthCubit>().reset();
    } on ProviderNotFoundException {
      // The screen can also be used without a StaffAuthCubit provider.
    }

    setState(() {
      _inviteCodeController.clear();
      _inviteStatus = InviteCodeStatus.idle;
      _validatedCompanyName = null;
      _remainingOpsManagers = null;
      _remainingTeamMembers = null;
      _selectedRole = 'OPERATIONS_MANAGER';
      _errorMessage = null;
      _isWarning = false;
      _showTryAnotherCode = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controlsEnabled = _isInviteCodeValid && !_isLoading;
    return AuthScreenShell(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AuthBackButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRouter.kRegisterRoleView),
                ),
                const Expanded(
                  child: Text(
                    'Staff Registration',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),

            const SizedBox(height: 25),

            const StaffSignupHeader(),

            const SizedBox(height: 28),

            InviteCodeField(
              controller: _inviteCodeController,
              onChanged: _onInviteCodeChanged,
              enabled: !_isLoading,
            ),

            InviteCodeStatusView(
              status: _inviteStatus,
              message: _inviteStatusMessage,
              companyName: _validatedCompanyName,
              remainingOpsManagers: _remainingOpsManagers,
              remainingTeamMembers: _remainingTeamMembers,
            ),

            const SizedBox(height: 25),

            StaffRoleSelector(
              selectedRole: _selectedRole,
              enabled: controlsEnabled,
              remainingOpsManagers: _remainingOpsManagers,
              remainingTeamMembers: _remainingTeamMembers,
              onChanged: (role) {
                setState(() {
                  _selectedRole = role;
                  _errorMessage = null;
                  _isWarning = false;
                  _showTryAnotherCode = false;
                });
              },
            ),

            const SizedBox(height: 25),

            StaffPersonalInfoForm(
              nameController: _nameController,
              emailController: _emailController,
              phoneController: _phoneController,
              enabled: controlsEnabled,
            ),

            const SizedBox(height: 25),

            StaffPasswordFields(
              passwordController: _passwordController,
              confirmPasswordController: _confirmPasswordController,
              confirmFieldKey: _confirmFieldKey,
              enabled: controlsEnabled,
            ),

            const SizedBox(height: 20),

            StaffSignupErrorBanner(
              message: _errorMessage,
              isWarning: _isWarning,
            ),

            if (_showTryAnotherCode) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: _isLoading ? null : _tryAnotherCode,
                child: const Text('Try another invite code'),
              ),
            ],

            const SizedBox(height: 22),

            StaffSignupButton(
              onPressed: _isInviteCodeValid && _canSubmit ? _submit : null,
              isLoading: _isLoading,
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
