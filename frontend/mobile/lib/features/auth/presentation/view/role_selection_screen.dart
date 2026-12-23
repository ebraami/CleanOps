import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_role_selection_card.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_screen_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AuthRoleSelectionView extends StatefulWidget {
  const AuthRoleSelectionView({super.key});

  @override
  State<AuthRoleSelectionView> createState() => _AuthRoleSelectionViewState();
}

class _AuthRoleSelectionViewState extends State<AuthRoleSelectionView> {
  String? _selectedRole;

  @override
  Widget build(BuildContext context) {
    return AuthScreenShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AuthBackButton(
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go(AppRouter.kLoginView),
              ),
              Expanded(
                child: Text(
                  'Choose your role',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 20 * context.widthScale,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),

          SizedBox(height: context.gap(10)),

          Text(
            'Pick how you will use CleanOps. You can always sign in later.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.authMuted,
              fontSize: 12 * context.widthScale,
              height: 1.35,
            ),
          ),

          SizedBox(height: context.gap(28)),

          AuthRoleSelectionCard(
            title: 'Citizen',
            description: 'Report street waste & track verified cleanups',
            iconAsset: 'assets/images/figma/role_citizen.svg',
            selected: _selectedRole == 'Citizen',
            onTap: () {
              setState(() => _selectedRole = 'Citizen');
              context.push(AppRouter.kCitizenSignupView);
            },
          ),

          SizedBox(height: context.gap(16)),

          AuthRoleSelectionCard(
            title: 'Company Staff',
            description: 'Join an approved company with an invite code',
            iconAsset: 'assets/images/figma/role_field_team.svg',
            badgeLabel: 'Invite code required',
            badgeIconAsset: 'assets/images/figma/icon_key.svg',
            selected: _selectedRole == 'Company Staff',
            iconBackground: const Color(0xFFFFE8D6),
            iconColor: AppColors.orange,
            onTap: () {
              setState(() => _selectedRole = 'Company Staff');
              context.push(AppRouter.kStaffSignupView);
            },
          ),

          SizedBox(height: context.gap(16)),

          AuthRoleSelectionCard(
            title: 'Cleaning Company',
            description: 'Register a new company & manager account',
            iconAsset: 'assets/images/figma/role_company.svg',
            badgeLabel: 'Requires Approval',
            badgeIconAsset: 'assets/images/figma/icon_approval.svg',
            selected: _selectedRole == 'Cleaning Company',
            iconBackground: const Color(0xFFFFE8D6),
            iconColor: AppColors.orange,
            onTap: () {
              setState(() => _selectedRole = 'Cleaning Company');
              context.push(AppRouter.kCompanyApplicationView);
            },
          ),
        ],
      ),
    );
  }
}
