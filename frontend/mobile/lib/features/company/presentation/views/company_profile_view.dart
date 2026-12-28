import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/features/company/presentation/cubit/company_profile_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_profile_state.dart';
import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/navigation/company_bottom_nav.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/profile/company_profile_header.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/profile/company_invite_code_card.dart';

import '../../data/models/company_profile.dart';

class CompanyProfileView extends StatelessWidget {
  const CompanyProfileView({super.key});

  static const _editRoute = '/company/profile/edit';

  void _navigateTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/company/dashboard');
        break;
      case 1:
        break;
      case 2:
        context.go('/company/staff');
        break;
      case 3:
        context.go('/company/teams-areas');
        break;
      case 4:
        context.go('/company/tickets');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CompanyUiTokens.background,
      bottomNavigationBar: CompanyBottomNav(
        currentIndex: 1,
        onTap: (index) => _navigateTab(context, index),
      ),
      body: SafeArea(
        child: BlocConsumer<CompanyProfileCubit, CompanyProfileState>(
          listener: (context, state) {
            if (state.successMessage != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    content: Text(state.successMessage!),
                  ),
                );
              context.read<CompanyProfileCubit>().clearMessages();
            }

            if (state.errorMessage != null && !state.hasCapacityError) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    content: Text(state.errorMessage!),
                  ),
                );
              context.read<CompanyProfileCubit>().clearMessages();
            }
          },
          builder: (context, state) {
            if (state.isLoading && !state.hasProfile) {
              return const Center(
                child: CircularProgressIndicator(color: CompanyUiTokens.orange),
              );
            }

            if (!state.hasProfile) {
              return _ProfileError(
                message:
                    state.errorMessage ?? 'Could not load company profile.',
                onRetry: () =>
                    context.read<CompanyProfileCubit>().loadProfile(),
              );
            }

            final profile = state.profile!;

            return RefreshIndicator(
              color: CompanyUiTokens.orange,
              onRefresh: () =>
                  context.read<CompanyProfileCubit>().loadProfile(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 2, 24, 24),
                children: [
                  CompanyProfileHeader(
                    onProfileTap: () => context.push('/company/account'),
                  ),
                  const SizedBox(height: 14),
                  const _SectionLabel('INVITE CODE'),
                  const SizedBox(height: 10),
                  CompanyInviteCodeCard(
                    inviteCode: profile.inviteCode,
                    isRegenerating: state.isRegeneratingInviteCode,
                    onCopy: () async {
                      await Clipboard.setData(
                        ClipboardData(text: profile.inviteCode),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text('Invite code copied.'),
                          ),
                        );
                    },
                    onRegenerate: () => _showRegenerateDialog(
                      context,
                      profile.inviteCode,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _SectionLabel('COMPANY PROFILE'),
                  const SizedBox(height: 10),
                  _CompanyDetailsCard(
                    profile: profile,
                    onEdit: () => context.push(_editRoute),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showRegenerateDialog(
    BuildContext context,
    String currentCode,
  ) async {
    final shouldRegenerate = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x99080F1F),
      builder: (_) => _RegenerateInviteDialog(currentCode: currentCode),
    );

    if (shouldRegenerate != true || !context.mounted) return;

    await context.read<CompanyProfileCubit>().regenerateInviteCode();
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: CompanyUiTokens.orange,
      ),
    );
  }
}

class _CompanyDetailsCard extends StatelessWidget {
  const _CompanyDetailsCard({required this.profile, required this.onEdit});

  final CompanyProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: CompanyUiTokens.navy,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(status: profile.status),
            ],
          ),
          const SizedBox(height: 14),
          _DetailRow(
            icon: Icons.location_on_outlined,
            text: profile.regionName,
          ),
          _DetailRow(icon: Icons.email_outlined, text: profile.contactEmail),
          if ((profile.contactPhone ?? '').trim().isNotEmpty)
            _DetailRow(icon: Icons.phone_outlined, text: profile.contactPhone!),
          const SizedBox(height: 2),
          _CapacitySummary(
            maxOpsManagers: profile.maxOpsManagers,
            maxTeamMembers: profile.maxTeamMembers,
          ),
          const SizedBox(height: 7),
          _OccupiedSummary(
            occupiedOpsManagers: profile.occupiedOpsManagers,
            occupiedTeamMembers: profile.occupiedTeamMembers,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton(
              onPressed: onEdit,
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: CompanyUiTokens.orange,
                side: const BorderSide(
                  color: CompanyUiTokens.orange,
                  width: 1.2,
                ),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              child: const Text('Edit Profile & Capacity'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CapacitySummary extends StatelessWidget {
  const _CapacitySummary({
    required this.maxOpsManagers,
    required this.maxTeamMembers,
  });

  final int maxOpsManagers;
  final int maxTeamMembers;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.groups_outlined,
          size: 17,
          color: CompanyUiTokens.secondaryText,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Max Ops Managers $maxOpsManagers  ·  '
            'Max Team Members $maxTeamMembers',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: CompanyUiTokens.navy,
            ),
          ),
        ),
      ],
    );
  }
}

class _OccupiedSummary extends StatelessWidget {
  const _OccupiedSummary({
    required this.occupiedOpsManagers,
    required this.occupiedTeamMembers,
  });

  final int occupiedOpsManagers;
  final int occupiedTeamMembers;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.access_time_rounded,
          size: 16,
          color: CompanyUiTokens.secondaryText,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Occupied (active + pending): '
            'Ops $occupiedOpsManagers · Team $occupiedTeamMembers',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: CompanyUiTokens.navy,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Icon(icon, size: 18, color: CompanyUiTokens.secondaryText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                color: CompanyUiTokens.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final CompanyStatus status;

  @override
  Widget build(BuildContext context) {
    final active = status == CompanyStatus.active;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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

class _RegenerateInviteDialog extends StatelessWidget {
  const _RegenerateInviteDialog({required this.currentCode});

  final String currentCode;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFFFFF0E5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.refresh_rounded,
                size: 28,
                color: CompanyUiTokens.orange,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Regenerate invite code?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: CompanyUiTokens.navy,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'The current code $currentCode stops working immediately. '
              'Staff who have not joined yet will need the new code.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13.5,
                height: 1.5,
                color: CompanyUiTokens.secondaryText,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE5484D),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Regenerate Code',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CompanyUiTokens.navy,
                  side: const BorderSide(color: CompanyUiTokens.border),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
