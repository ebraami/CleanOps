import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/clean_ops_input.dart';

class ManagerAccountSection extends StatelessWidget {
  const ManagerAccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompanyApplicationCubit, CompanyApplicationState>(
      builder: (context, state) {
        final cubit = context.read<CompanyApplicationCubit>();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle(title: 'MANAGER ACCOUNT'),

            const SizedBox(height: 12),

            // Full Name
            CleanOpsInput(
              hint: 'Full name',
              iconAsset: 'assets/images/figma/icon_person.svg',
              validator: Validators.fullName,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateFullName,
            ),

            const SizedBox(height: 13),

            // Email
            CleanOpsInput(
              hint: 'Email address',
              iconAsset: 'assets/images/figma/icon_mail.svg',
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
              isPassword: true,
              validator: Validators.password,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updatePassword,
            ),

            const SizedBox(height: 13),

            // Confirm Password
            CleanOpsInput(
              hint: 'Confirm password',
              iconAsset: 'assets/images/figma/icon_lock.svg',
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
