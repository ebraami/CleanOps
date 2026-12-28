import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_state.dart';
import '../../../../data/models/company_staff.dart';
import '../../../../data/models/company_team.dart';

class CompanyStaffHeader extends StatelessWidget {
  const CompanyStaffHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Staff',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: CompanyUiTokens.navy,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Approvals & team assignment',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    color: CompanyUiTokens.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'My Account',
            child: InkWell(
              onTap: () => context.push('/company/account'),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: CompanyUiTokens.border),
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: CompanyUiTokens.navy,
                  size: 21,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CompanyStaffTabs extends StatelessWidget {
  const CompanyStaffTabs({
    required this.pendingCount,
    required this.operationsManagersCount,
    required this.teamMembersCount,
    required this.rejectedCount,
    super.key,
  });

  final int pendingCount;
  final int operationsManagersCount;
  final int teamMembersCount;
  final int rejectedCount;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      'Pending Approval ($pendingCount)',
      'Ops Managers ($operationsManagersCount)',
      'Team Members ($teamMembersCount)',
      'Rejected ($rejectedCount)',
    ];

    return Container(
      height: 49,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CompanyUiTokens.border)),
      ),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        padding: EdgeInsets.zero,
        labelPadding: const EdgeInsets.symmetric(horizontal: 12),
        indicatorColor: CompanyUiTokens.orange,
        indicatorWeight: 2.5,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: CompanyUiTokens.orange,
        unselectedLabelColor: CompanyUiTokens.secondaryText,
        labelStyle: const TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        tabs: tabs.map((tab) => Tab(text: tab)).toList(),
      ),
    );
  }
}

class CompanyStaffList extends StatelessWidget {
  const CompanyStaffList({
    required this.staff,
    required this.teams,
    this.pending = false,
    this.rejected = false,
    super.key,
  });

  final List<CompanyStaff> staff;
  final List<CompanyTeam> teams;
  final bool pending;
  final bool rejected;

  void _showReviewSheet(BuildContext context, CompanyStaff member) {
    final staffCubit = context.read<CompanyStaffCubit>();
    staffCubit
      ..clearMessages()
      ..selectTeam(null);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: staffCubit,
        child: CompanyStaffReviewSheet(member: member, teams: teams),
      ),
    ).whenComplete(() {
      if (!staffCubit.isClosed) {
        staffCubit.selectTeam(null);
      }
    });
  }

  void _showManageSheet(BuildContext context, CompanyStaff member) {
    final staffCubit = context.read<CompanyStaffCubit>();
    staffCubit
      ..clearMessages()
      ..selectTeam(member.teamId);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: staffCubit,
        child: CompanyStaffManageSheet(member: member, teams: teams),
      ),
    ).whenComplete(() {
      if (!staffCubit.isClosed) {
        staffCubit.selectTeam(null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (staff.isEmpty) {
      return RefreshIndicator(
        color: CompanyUiTokens.orange,
        onRefresh: () => context.read<CompanyStaffCubit>().refresh(),
        child: CompanyStaffEmptyState(pending: pending),
      );
    }

    return RefreshIndicator(
      color: CompanyUiTokens.orange,
      onRefresh: () => context.read<CompanyStaffCubit>().refresh(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        itemCount: staff.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final member = staff[index];

          return CompanyStaffCard(
            member: member,
            pending: pending,
            rejected: rejected,
            onReview: () => _showReviewSheet(context, member),
            onManage: !pending && !rejected
                ? () => _showManageSheet(context, member)
                : null,
          );
        },
      ),
    );
  }
}

class CompanyStaffCard extends StatelessWidget {
  const CompanyStaffCard({
    required this.member,
    required this.pending,
    required this.rejected,
    required this.onReview,
    this.onManage,
    super.key,
  });

  final CompanyStaff member;
  final bool pending;
  final bool rejected;
  final VoidCallback onReview;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final role = member.role == CompanyStaffRole.operationsManager
        ? 'Operations Manager'
        : 'Team Member';
    final statusDate = switch (member.status) {
      CompanyStaffStatus.active =>
        member.approvedAt != null
            ? 'Approved ${_formatDate(member.approvedAt!)}'
            : null,
      CompanyStaffStatus.rejected =>
        member.rejectedAt != null
            ? 'Rejected ${_formatDate(member.rejectedAt!)}'
            : null,
      _ =>
        member.appliedAt != null
            ? 'Applied ${_formatDate(member.appliedAt!)}'
            : null,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFFFF0E5),
                child: Text(
                  member.initials,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: CompanyUiTokens.orange,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: CompanyUiTokens.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      member.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 10.5,
                        color: CompanyUiTokens.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              CompanyStaffStatusBadge(
                status: rejected ? CompanyStaffStatus.rejected : member.status,
              ),
            ],
          ),
          if ((member.phone ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.phone_outlined,
                  size: 15,
                  color: CompanyUiTokens.secondaryText,
                ),
                const SizedBox(width: 7),
                Text(
                  member.phone!,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    color: CompanyUiTokens.navy,
                  ),
                ),
              ],
            ),
          ],
          if (statusDate != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: CompanyUiTokens.secondaryText,
                ),
                const SizedBox(width: 6),
                Text(
                  statusDate,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 10.5,
                    color: CompanyUiTokens.secondaryText,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 13),
          Row(
            children: [
              _StaffRoleBadge(label: role),
              const SizedBox(width: 7),
              if ((member.teamName ?? '').isNotEmpty)
                Expanded(
                  child: Text(
                    member.teamName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 10,
                      color: CompanyUiTokens.secondaryText,
                    ),
                  ),
                )
              else if (member.role == CompanyStaffRole.teamMember)
                const Expanded(
                  child: Text(
                    'No team assigned',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 10,
                      color: CompanyUiTokens.secondaryText,
                    ),
                  ),
                ),
            ],
          ),
          if (pending) ...[
            const SizedBox(height: 13),
            SizedBox(
              height: 36,
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onReview,
                style: OutlinedButton.styleFrom(
                  foregroundColor: CompanyUiTokens.orange,
                  backgroundColor: Colors.white,
                  side: const BorderSide(
                    color: CompanyUiTokens.orange,
                    width: 1,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  'Review Application',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ] else if (onManage != null) ...[
            const SizedBox(height: 13),
            SizedBox(
              height: 36,
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onManage,
                style: OutlinedButton.styleFrom(
                  foregroundColor: CompanyUiTokens.navy,
                  backgroundColor: Colors.white,
                  side: const BorderSide(
                    color: CompanyUiTokens.border,
                    width: 1.2,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  member.status == CompanyStaffStatus.suspended
                      ? 'Reactivate'
                      : (member.role == CompanyStaffRole.teamMember
                            ? 'Manage Team / Status'
                            : 'Manage Status'),
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

class CompanyStaffStatusBadge extends StatelessWidget {
  const CompanyStaffStatusBadge({
    required this.status,
    super.key,
  });

  final CompanyStaffStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color, bg) = switch (status) {
      CompanyStaffStatus.active => (
        'Active',
        CompanyUiTokens.success,
        CompanyUiTokens.activeBackground,
      ),
      CompanyStaffStatus.pendingApproval => (
        'Pending Approval',
        const Color(0xFFB46A00),
        const Color(0xFFFFF4E0),
      ),
      CompanyStaffStatus.suspended => (
        'Suspended',
        const Color(0xFF4B5563),
        const Color(0xFFF0F2F5),
      ),
      CompanyStaffStatus.rejected => (
        'Rejected',
        CompanyUiTokens.error,
        CompanyUiTokens.rejectedBackground,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _StaffRoleBadge extends StatelessWidget {
  const _StaffRoleBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F3F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: CompanyUiTokens.navy,
        ),
      ),
    );
  }
}

class CompanyStaffEmptyState extends StatelessWidget {
  const CompanyStaffEmptyState({required this.pending, super.key});

  final bool pending;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 90),
        Icon(
          Icons.people_outline_rounded,
          size: 52,
          color: CompanyUiTokens.secondaryText.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 16),
        Text(
          pending ? 'No pending applications' : 'No staff members found',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: CompanyUiTokens.navy,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Staff members will appear here when available.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            color: CompanyUiTokens.secondaryText,
          ),
        ),
      ],
    );
  }
}

class CompanyStaffReviewSheet extends StatelessWidget {
  const CompanyStaffReviewSheet({
    required this.member,
    required this.teams,
    super.key,
  });

  final CompanyStaff member;
  final List<CompanyTeam> teams;

  @override
  Widget build(BuildContext context) {
    final isTeamMember = member.role == CompanyStaffRole.teamMember;

    return BlocBuilder<CompanyStaffCubit, CompanyStaffState>(
      builder: (context, state) {
        final cubit = context.read<CompanyStaffCubit>();

        final selectedTeam =
            teams.any((team) => team.id == state.selectedTeamId)
            ? state.selectedTeamId
            : null;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                MediaQuery.viewInsetsOf(context).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3E7EE),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Review application',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: CompanyUiTokens.navy,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEEF2F8),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 19,
                            color: CompanyUiTokens.navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),

                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: const Color(0xFFEEF2F8),
                        child: Text(
                          member.initials,
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: CompanyUiTokens.orange,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: CompanyUiTokens.navy,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              member.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 12,
                                color: CompanyUiTokens.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DecisionBadge(
                        label: isTeamMember
                            ? 'Team Member'
                            : 'Operations Manager',
                        backgroundColor: const Color(0xFFE8F1FD),
                        borderColor: const Color(0xFF3B82F6),
                        textColor: const Color(0xFF1D4E9E),
                      ),
                      const _DecisionBadge(
                        label: 'Pending Approval',
                        backgroundColor: Color(0xFFFFF4E0),
                        borderColor: Color(0xFFF5A623),
                        textColor: Color(0xFF7A4A00),
                      ),
                    ],
                  ),

                  if ((member.phone ?? '').isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _StaffDetailRow(
                      icon: Icons.phone_outlined,
                      value: member.phone!,
                    ),
                  ],

                  if (isTeamMember) ...[
                    const SizedBox(height: 28),
                    const Text(
                      'TEAM ASSIGNMENT (REQUIRED FOR TEAM MEMBER)',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: CompanyUiTokens.orange,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Assign to Team',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: CompanyUiTokens.navy,
                      ),
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      height: 54,
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedTeam,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: CompanyUiTokens.secondaryText,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Select a team',
                          hintStyle: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 14,
                            color: CompanyUiTokens.secondaryText,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: CompanyUiTokens.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: CompanyUiTokens.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: CompanyUiTokens.orange,
                              width: 1.3,
                            ),
                          ),
                        ),
                        items: teams.map((team) {
                          final statusTag = team.isActive
                              ? ''
                              : ' · Inactive (Setup)';
                          return DropdownMenuItem<String>(
                            value: team.id,
                            child: Text(
                              '${team.name} (${team.activeMembersCount}/${team.maxMembers})$statusTag',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: state.isProcessing || teams.isEmpty
                            ? null
                            : cubit.selectTeam,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'A Team Member must be assigned to a team to be approved. Inactive setup teams are included so you can add your first team member before activating the team.',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 12,
                        height: 1.45,
                        color: CompanyUiTokens.secondaryText,
                      ),
                    ),
                    if (teams.isEmpty) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Create a team in Teams & Areas first.',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12,
                          color: CompanyUiTokens.error,
                        ),
                      ),
                    ],
                  ],

                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CompanyUiTokens.rejectedBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: CompanyUiTokens.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: CompanyUiTokens.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 12,
                                color: Color(0xFF8A1F17),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 28),

                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: OutlinedButton(
                      onPressed:
                          state.isProcessing ||
                              (isTeamMember && selectedTeam == null)
                          ? null
                          : () => _approve(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0B1F44),
                        disabledForegroundColor: CompanyUiTokens.secondaryText,
                        side: BorderSide(
                          color: state.isProcessing ||
                                  (isTeamMember && selectedTeam == null)
                              ? CompanyUiTokens.border
                              : CompanyUiTokens.orange,
                          width: 2,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(29),
                        ),
                      ),
                      child: state.isProcessing
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: CompanyUiTokens.orange,
                              ),
                            )
                          : Text(
                              isTeamMember ? 'Approve & Assign' : 'Approve',
                              style: const TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      onPressed: state.isProcessing
                          ? null
                          : () => _confirmReject(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFFA63A27),
                        side: const BorderSide(
                          color: Color(0xFFF0705A),
                          width: 1.5,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(27),
                        ),
                      ),
                      child: const Text(
                        'Reject',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _approve(BuildContext context) async {
    final cubit = context.read<CompanyStaffCubit>();

    await cubit.approveStaff(member.id);

    if (!context.mounted) return;

    if (!cubit.state.isProcessing && cubit.state.errorCode == null) {
      Navigator.pop(context);
    }
  }

  Future<void> _confirmReject(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x99080F1F),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 32),
          child: Container(
            width: 326,
            height: 330,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 16,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFE9E9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFE5484D),
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Reject staff application?',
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
                  '${member.fullName} will not get access to your company. '
                  'This action cannot be undone.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    height: 1.5,
                    color: CompanyUiTokens.secondaryText,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext, true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE5484D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Reject Application',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext, false);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CompanyUiTokens.navy,
                      backgroundColor: Colors.white,
                      side: const BorderSide(
                        color: CompanyUiTokens.border,
                        width: 1.2,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final cubit = context.read<CompanyStaffCubit>();

    await cubit.rejectStaff(member.id);

    if (!context.mounted) return;

    if (!cubit.state.isProcessing && cubit.state.errorCode == null) {
      Navigator.pop(context);
    }
  }
}

class _StaffDetailRow extends StatelessWidget {
  const _StaffDetailRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: CompanyUiTokens.secondaryText),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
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

class _DecisionBadge extends StatelessWidget {
  const _DecisionBadge({
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}

class CompanyStaffManageSheet extends StatelessWidget {
  const CompanyStaffManageSheet({
    required this.member,
    required this.teams,
    super.key,
  });

  final CompanyStaff member;
  final List<CompanyTeam> teams;

  @override
  Widget build(BuildContext context) {
    final isTeamMember = member.role == CompanyStaffRole.teamMember;
    final isSuspended = member.status == CompanyStaffStatus.suspended;

    return BlocBuilder<CompanyStaffCubit, CompanyStaffState>(
      builder: (context, state) {
        final cubit = context.read<CompanyStaffCubit>();
        final selectedTeam =
            teams.any((team) => team.id == state.selectedTeamId)
            ? state.selectedTeamId
            : member.teamId;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                MediaQuery.viewInsetsOf(context).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3E7EE),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Manage Staff Member',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: CompanyUiTokens.navy,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: state.isProcessing
                            ? null
                            : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    member.fullName,
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: CompanyUiTokens.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    member.email,
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      color: CompanyUiTokens.secondaryText,
                    ),
                  ),
                  if (isTeamMember && !isSuspended && teams.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Reassign Team',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: CompanyUiTokens.navy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: teams.any((t) => t.id == selectedTeam)
                          ? selectedTeam
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      items: teams.map((team) {
                        final tag = team.isActive ? '' : ' · Inactive (Setup)';
                        return DropdownMenuItem<String>(
                          value: team.id,
                          child: Text(
                            '${team.name} (${team.activeMembersCount}/${team.maxMembers})$tag',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: state.isProcessing ? null : cubit.selectTeam,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                        onPressed:
                            state.isProcessing ||
                                selectedTeam == null ||
                                selectedTeam == member.teamId
                            ? null
                            : () async {
                                final ok = await cubit.updateStaff(
                                  staffId: member.id,
                                  teamId: selectedTeam,
                                  successMessage: 'Team reassigned.',
                                );
                                if (ok && context.mounted) {
                                  Navigator.pop(context);
                                }
                              },
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Save Team Assignment'),
                      ),
                    ),
                  ],
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 12,
                        color: CompanyUiTokens.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: state.isProcessing
                          ? null
                          : () async {
                              final ok = await cubit.updateStaff(
                                staffId: member.id,
                                status: isSuspended
                                    ? CompanyStaffStatus.active
                                    : CompanyStaffStatus.suspended,
                                successMessage: isSuspended
                                    ? 'Staff member reactivated.'
                                    : 'Staff member suspended.',
                              );
                              if (ok && context.mounted) {
                                Navigator.pop(context);
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: isSuspended
                            ? CompanyUiTokens.orange
                            : CompanyUiTokens.error,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      child: state.isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              isSuspended
                                  ? 'Reactivate Account'
                                  : 'Suspend Account',
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class CompanyStaffError extends StatelessWidget {
  const CompanyStaffError({
    required this.message,
    required this.onRetry,
    super.key,
  });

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
            const Icon(
              Icons.cloud_off_outlined,
              size: 44,
              color: CompanyUiTokens.error,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                color: CompanyUiTokens.secondaryText,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
