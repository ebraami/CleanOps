import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/clean_ops_input.dart';

class CompanyDetailsSection extends StatelessWidget {
  const CompanyDetailsSection({super.key});

  static const Color _iconColor = Color(0xFF252B33);

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompanyApplicationCubit, CompanyApplicationState>(
      builder: (context, state) {
        final cubit = context.read<CompanyApplicationCubit>();
        final enabled = state.status != CompanyApplicationStatus.submitting;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle(title: 'COMPANY DETAILS'),

            const SizedBox(height: 12),

            CleanOpsInput(
              hint: 'Company name',
              iconAsset: 'assets/images/figma/role_company.svg',
              iconColor: _iconColor,
              enabled: enabled,
              maxLength: 180,
              validator: (value) =>
                  Validators.notEmpty(value, 'Please enter your company name.') ??
                  Validators.maxLength(value, 180, 'Company name'),
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateCompanyName,
            ),

            const SizedBox(height: 13),

            CleanOpsInput(
              hint: 'Region name',
              iconAsset: 'assets/images/figma/citizen_pin.svg',
              iconColor: _iconColor,
              enabled: enabled,
              maxLength: 120,
              validator: (value) =>
                  Validators.notEmpty(value, 'Please enter your region name.') ??
                  Validators.maxLength(value, 120, 'Region name'),
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateRegionName,
            ),

            const SizedBox(height: 13),

            CleanOpsInput(
              hint: 'Company contact email',
              iconAsset: 'assets/images/figma/icon_mail.svg',
              enabled: enabled,
              maxLength: 255,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateCompanyEmail,
            ),

            const SizedBox(height: 13),

            CleanOpsInput(
              hint: 'Company contact phone (optional)',
              iconAsset: 'assets/images/figma/icon_phone.svg',
              enabled: enabled,
              maxLength: 30,
              keyboardType: TextInputType.phone,
              validator: Validators.optionalPhone,
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateCompanyPhone,
            ),

            const SizedBox(height: 13),

            CleanOpsInput(
              hint: 'Headquarters address (optional)',
              iconAsset: 'assets/images/figma/company_icon_building.svg',
              iconColor: _iconColor,
              enabled: enabled,
              maxLength: 255,
              validator: (v) =>
                  Validators.maxLength(v, 255, 'Headquarters address'),
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateHeadquartersAddress,
            ),

            const SizedBox(height: 13),

            CleanOpsInput(
              hint: 'Registration number (optional)',
              iconAsset: 'assets/images/figma/icon_approval.svg',
              iconColor: _iconColor,
              enabled: enabled,
              maxLength: 100,
              validator: (v) =>
                  Validators.maxLength(v, 100, 'Registration number'),
              textInputAction: TextInputAction.next,
              onChanged: cubit.updateRegistrationNumber,
            ),

            const SizedBox(height: 13),

            CleanOpsInput(
              hint: 'Description (optional)',
              prefixIconData: Icons.notes_outlined,
              iconColor: _iconColor,
              enabled: enabled,
              height: 110,
              maxLines: 4,
              maxLength: 2000,
              keyboardType: TextInputType.multiline,
              validator: (v) => Validators.maxLength(v, 2000, 'Description'),
              textInputAction: TextInputAction.newline,
              onChanged: cubit.updateDescription,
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
        color: AppColors.orangeText,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }
}
