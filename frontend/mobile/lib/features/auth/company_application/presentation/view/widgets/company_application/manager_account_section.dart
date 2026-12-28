import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_state.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_strength_meter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/clean_ops_input.dart';

class ManagerAccountSection extends StatefulWidget {
  const ManagerAccountSection({super.key});

  @override
  State<ManagerAccountSection> createState() => _ManagerAccountSectionState();
}

class _ManagerAccountSectionState extends State<ManagerAccountSection> {
  final _confirmFieldKey = GlobalKey<FormFieldState<String>>();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompanyApplicationCubit, CompanyApplicationState>(
      builder: (context, state) {
        final cubit = context.read<CompanyApplicationCubit>();
        final enabled = state.status != CompanyApplicationStatus.submitting;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle(title: 'MANAGER ACCOUNT'),

            const SizedBox(height: 12),

            // Full Name
            CleanOpsInput(
              hint: 'Full name',
              iconAsset: 'assets/images/figma/icon_person.svg',
              enabled: enabled,
              maxLength: 150,
              validator: Validators.fullName,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateFullName,
            ),

            const SizedBox(height: 13),

            // Email
            CleanOpsInput(
              hint: 'Email address',
              iconAsset: 'assets/images/figma/icon_mail.svg',
              enabled: enabled,
              maxLength: 255,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateEmail,
            ),

            const SizedBox(height: 13),

            // Phone
            CleanOpsInput(
              hint: 'Phone number (optional)',
              iconAsset: 'assets/images/figma/icon_phone.svg',
              enabled: enabled,
              maxLength: 30,
              keyboardType: TextInputType.phone,
              validator: Validators.optionalPhone,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updatePhone,
            ),

            const SizedBox(height: 13),

            // Password
            CleanOpsInput(
              hint: 'Password',
              iconAsset: 'assets/images/figma/icon_lock.svg',
              enabled: enabled,
              maxLength: 128,
              isPassword: true,
              validator: Validators.password,
              textInputAction: TextInputAction.next,
              onChanged: (value) {
                cubit.updatePassword(value);
                if (state.confirmPassword.isNotEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _confirmFieldKey.currentState?.validate();
                  });
                }
              },
            ),

            const SizedBox(height: 8),

            PasswordStrengthMeter(password: state.password),

            const SizedBox(height: 13),

            // Confirm Password
            CleanOpsInput(
              hint: 'Confirm password',
              iconAsset: 'assets/images/figma/icon_lock.svg',
              fieldKey: _confirmFieldKey,
              enabled: enabled,
              maxLength: 128,
              isPassword: true,
              validator: (value) =>
                  Validators.matchesPassword(value, state.password),
              textInputAction: TextInputAction.done,
              onChanged: cubit.updateConfirmPassword,
            ),
          ],
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.orange,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }
}
