import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/company/data/models/company_profile.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_profile_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_profile_state.dart';
import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';

class CompanyProfileEditView extends StatefulWidget {
  const CompanyProfileEditView({super.key});

  @override
  State<CompanyProfileEditView> createState() => _CompanyProfileEditViewState();
}

class _CompanyProfileEditViewState extends State<CompanyProfileEditView> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _regionController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _registrationController = TextEditingController();
  final _descriptionController = TextEditingController();

  bool _initialized = false;
  int _maxOpsManagers = 1;
  int _maxTeamMembers = 1;

  @override
  void dispose() {
    _nameController.dispose();
    _regionController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _registrationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _initialize(CompanyProfile profile) {
    if (_initialized) return;

    _nameController.text = profile.name;
    _regionController.text = profile.regionName;
    _emailController.text = profile.contactEmail;
    _phoneController.text = profile.contactPhone ?? '';
    _addressController.text = profile.headquartersAddress ?? '';
    _registrationController.text = profile.registrationNo ?? '';
    _descriptionController.text = profile.description ?? '';

    _maxOpsManagers = profile.maxOpsManagers;
    _maxTeamMembers = profile.maxTeamMembers;
    _initialized = true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CompanyUiTokens.background,
      body: SafeArea(
        child: BlocConsumer<CompanyProfileCubit, CompanyProfileState>(
          listener: (context, state) {
            if (state.successMessage != null && !state.isSaving) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.successMessage!)));
              context.pop();
            }
          },
          builder: (context, state) {
            if (!state.hasProfile && state.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!state.hasProfile) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        state.errorMessage ?? 'Profile is unavailable.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        children: [
                          OutlinedButton(
                            onPressed: () => context.pop(),
                            child: const Text('Back'),
                          ),
                          FilledButton(
                            onPressed: () => context
                                .read<CompanyProfileCubit>()
                                .loadProfile(),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }

            final profile = state.profile!;
            _initialize(profile);

            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: state.isSaving ? null : () => context.pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: CompanyUiTokens.navy,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Company Profile',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: CompanyUiTokens.navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _ProfileField(
                    label: 'Company name',
                    controller: _nameController,
                    requiredField: true,
                    maxLength: 150,
                    enabled: !state.isSaving,
                  ),
                  _ProfileField(
                    label: 'Region name',
                    controller: _regionController,
                    requiredField: true,
                    maxLength: 150,
                    enabled: !state.isSaving,
                  ),
                  _ProfileField(
                    label: 'Contact email',
                    controller: _emailController,
                    requiredField: true,
                    maxLength: 255,
                    enabled: !state.isSaving,
                    keyboardType: TextInputType.emailAddress,
                    validator: Validators.email,
                  ),
                  _ProfileField(
                    label: 'Contact phone (optional)',
                    controller: _phoneController,
                    maxLength: 30,
                    enabled: !state.isSaving,
                    keyboardType: TextInputType.phone,
                    validator: Validators.optionalPhone,
                  ),
                  _ProfileField(
                    label: 'Headquarters address (optional)',
                    controller: _addressController,
                    maxLength: 255,
                    enabled: !state.isSaving,
                  ),
                  _ProfileField(
                    label: 'Registration no. (optional)',
                    controller: _registrationController,
                    maxLength: 100,
                    enabled: !state.isSaving,
                  ),
                  _ProfileField(
                    label: 'Description (optional)',
                    controller: _descriptionController,
                    maxLines: 4,
                    maxLength: 2000,
                    enabled: !state.isSaving,
                  ),
                  const SizedBox(height: 18),
                  const _EditSectionLabel('CAPACITY'),
                  const SizedBox(height: 12),
                  _CapacityStepper(
                    title: 'Max Operations Managers',
                    subtitle:
                        'Occupied (active + pending): ${profile.occupiedOpsManagers}',
                    value: _maxOpsManagers,
                    enabled: !state.isSaving,
                    hasError: state.hasCapacityError &&
                        _maxOpsManagers < profile.occupiedOpsManagers,
                    onChanged: (value) =>
                        setState(() => _maxOpsManagers = value),
                  ),
                  const SizedBox(height: 14),
                  _CapacityStepper(
                    title: 'Max Team Members',
                    subtitle:
                        'Occupied (active + pending): ${profile.occupiedTeamMembers}',
                    value: _maxTeamMembers,
                    enabled: !state.isSaving,
                    hasError: state.hasCapacityError &&
                        _maxTeamMembers < profile.occupiedTeamMembers,
                    onChanged: (value) =>
                        setState(() => _maxTeamMembers = value),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Company status',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: CompanyUiTokens.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _EditStatusBadge(status: profile.status),
                  ),
                  if (state.hasCapacityError) ...[
                    const SizedBox(height: 16),
                    _CapacityErrorBanner(
                      message:
                          state.errorMessage ??
                          'Capacity cannot be lower than the current occupied slots.',
                    ),
                  ],
                  if (state.errorMessage != null &&
                      !state.hasCapacityError) ...[
                    const SizedBox(height: 12),
                    Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        color: CompanyUiTokens.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 58,
                    child: OutlinedButton(
                      onPressed: state.isSaving ? null : () => _save(profile),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: CompanyUiTokens.navy,
                        side: const BorderSide(
                          color: CompanyUiTokens.orange,
                          width: 2,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      child: state.isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: CompanyUiTokens.orange,
                              ),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _save(CompanyProfile current) async {
    if (!_formKey.currentState!.validate()) return;

    final updated = current.copyWith(
      name: _nameController.text.trim(),
      regionName: _regionController.text.trim(),
      contactEmail: _emailController.text.trim(),
      contactPhone: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      headquartersAddress: _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim(),
      registrationNo: _registrationController.text.trim().isEmpty
          ? null
          : _registrationController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      clearContactPhone: _phoneController.text.trim().isEmpty,
      clearHeadquartersAddress: _addressController.text.trim().isEmpty,
      clearRegistrationNo: _registrationController.text.trim().isEmpty,
      clearDescription: _descriptionController.text.trim().isEmpty,
      maxOpsManagers: _maxOpsManagers,
      maxTeamMembers: _maxTeamMembers,
    );

    await context.read<CompanyProfileCubit>().updateProfile(updated);
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({
    required this.label,
    required this.controller,
    this.requiredField = false,
    this.enabled = true,
    this.maxLength,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final bool requiredField;
  final bool enabled;
  final int? maxLength;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            enabled: enabled,
            maxLength: maxLength,
            keyboardType: keyboardType,
            maxLines: maxLines,
            validator:
                validator ??
                (requiredField
                    ? (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) return 'This field is required.';
                        if (trimmed.length < 2) {
                          return 'Enter at least 2 characters.';
                        }
                        return null;
                      }
                    : null),
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              color: CompanyUiTokens.navy,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 15,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Color(0xFFE3E7EE)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Color(0xFFE3E7EE)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(
                  color: CompanyUiTokens.orange,
                  width: 1.4,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: CompanyUiTokens.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditSectionLabel extends StatelessWidget {
  const _EditSectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: CompanyUiTokens.orange,
      ),
    );
  }
}

class _CapacityStepper extends StatelessWidget {
  const _CapacityStepper({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.hasError = false,
  });

  final String title;
  final String subtitle;
  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: hasError ? const Color(0xFFFFF5F5) : Colors.white,
        border: Border.all(
          color: hasError ? CompanyUiTokens.error : CompanyUiTokens.border,
          width: hasError ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CompanyUiTokens.navy,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    color: CompanyUiTokens.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Decrease $title',
            child: _StepperButton(
              icon: Icons.remove,
              onTap: enabled && value > 1 ? () => onChanged(value - 1) : null,
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: CompanyUiTokens.navy,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Increase $title',
            child: _StepperButton(
              icon: Icons.add,
              isPrimary: true,
              onTap: enabled ? () => onChanged(value + 1) : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 36,
      child: Material(
        color: isPrimary ? CompanyUiTokens.orange : const Color(0xFFEEF2F8),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Icon(
            icon,
            size: 18,
            color: isPrimary ? Colors.white : CompanyUiTokens.navy,
          ),
        ),
      ),
    );
  }
}

class _EditStatusBadge extends StatelessWidget {
  const _EditStatusBadge({required this.status});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context) {
    final active = status == CompanyStatus.active;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active
            ? CompanyUiTokens.activeBackground
            : CompanyUiTokens.inactiveBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? const Color(0xFF2E9B3E) : CompanyUiTokens.border,
        ),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: active
              ? CompanyUiTokens.activeForeground
              : CompanyUiTokens.inactiveForeground,
        ),
      ),
    );
  }
}

class _CapacityErrorBanner extends StatelessWidget {
  const _CapacityErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9A4A4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: CompanyUiTokens.error,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Capacity limit exceeded',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: CompanyUiTokens.error,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12,
                    height: 1.4,
                    color: CompanyUiTokens.error,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
