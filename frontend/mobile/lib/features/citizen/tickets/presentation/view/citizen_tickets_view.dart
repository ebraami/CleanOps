import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:clean_ops/core/widgets/clean_ops_feedback.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/core/widgets/max_width_box.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_bottom_nav.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_cubit.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_state.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/citizen_ticket_card.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_delete_dialog.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_form_sheet.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_loading_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenTicketsView extends StatelessWidget {
  const CitizenTicketsView({
    required this.ticketsRepository,
    required this.reportsRepository,
    super.key,
  });

  final CitizenTicketsRepository ticketsRepository;
  final CitizenReportsRepository reportsRepository;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CitizenTicketsCubit(ticketsRepository, reportsRepository),
    child: const _CitizenTicketsContent(),
  );
}

class _CitizenTicketsContent extends StatefulWidget {
  const _CitizenTicketsContent();

  @override
  State<_CitizenTicketsContent> createState() => _CitizenTicketsContentState();
}

class _CitizenTicketsContentState extends State<_CitizenTicketsContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CitizenTicketsCubit>().load();
    });
  }

  void _showForm({CitizenTicket? ticket}) {
    final cubit = context.read<CitizenTicketsCubit>();
    cubit.clearError();
    showCleanOpsSheet<void>(
      context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: TicketFormSheet(ticket: ticket),
      ),
    );
  }

  Future<void> _deleteTicket(String id) async {
    final confirmed = await TicketDeleteDialog.show(context);
    if (confirmed != true || !mounted) return;
    final success = await context.read<CitizenTicketsCubit>().cancelTicket(id);
    if (!mounted) return;
    if (success) {
      CleanOpsSnackBar.show(context, 'Ticket deleted.', isSuccess: true);
    } else {
      _showActionError();
    }
  }

  Future<void> _confirmResolution(String id) async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Confirm resolution?',
      message: 'This ticket will be marked as closed.',
      confirmLabel: 'Confirm Resolution',
      cancelLabel: 'Keep Open',
      isDestructive: false,
    );
    if (confirmed != true || !mounted) return;
    final success = await context
        .read<CitizenTicketsCubit>()
        .confirmResolution(id, confirmed: true);
    if (!mounted) return;
    if (success) {
      CleanOpsSnackBar.show(context, 'Resolution confirmed.', isSuccess: true);
    } else {
      _showActionError();
    }
  }

  Future<void> _reopenResolution(String id) async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Reopen this ticket?',
      message:
          'The ticket will return to review so the team can investigate again.',
      confirmLabel: 'Reopen Ticket',
      cancelLabel: 'Cancel',
      isDestructive: false,
    );
    if (confirmed != true || !mounted) return;
    final success = await context
        .read<CitizenTicketsCubit>()
        .confirmResolution(id, confirmed: false);
    if (!mounted) return;
    if (success) {
      CleanOpsSnackBar.show(context, 'Ticket reopened for review.', isSuccess: true);
    } else {
      _showActionError();
    }
  }

  void _showActionError() {
    final message = context.read<CitizenTicketsCubit>().state.errorMessage;
    CleanOpsSnackBar.show(
      context,
      message ?? 'The action could not be completed.',
      isError: true,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    bottomNavigationBar: const CitizenBottomNav(
      currentPath: '/citizen/tickets',
    ),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.surface, AppColors.authGradientBottom],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final inset = constraints.maxWidth < 360 ? 16.0 : 24.0;
            return MaxWidthBox(
              maxWidth: 480,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(inset, 24, inset, 12),
                    child: CleanOpsPageHeader(
                      title: 'Support & Tickets',
                      subtitle: 'Help with a report or the app',
                      trailing: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: FilledButton.icon(
                          onPressed: () => _showForm(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'New Ticket',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.orange,
                            foregroundColor: AppColors.navyDeep,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: const StadiumBorder(),
                            textStyle: AppTextStyles.caption.copyWith(
                              color: AppColors.navyDeep,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _TicketsBody(
                      horizontalInset: inset,
                      onEdit: (ticket) => _showForm(ticket: ticket),
                      onDelete: _deleteTicket,
                      onConfirmResolution: _confirmResolution,
                      onReopenResolution: _reopenResolution,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _TicketsBody extends StatelessWidget {
  const _TicketsBody({
    required this.horizontalInset,
    required this.onEdit,
    required this.onDelete,
    required this.onConfirmResolution,
    required this.onReopenResolution,
  });

  final double horizontalInset;
  final ValueChanged<CitizenTicket?> onEdit;
  final ValueChanged<String> onDelete;
  final ValueChanged<String> onConfirmResolution;
  final ValueChanged<String> onReopenResolution;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CitizenTicketsCubit, CitizenTicketsState>(
    builder: (context, state) => RefreshIndicator(
      color: AppColors.orange,
      onRefresh: context.read<CitizenTicketsCubit>().refresh,
      child: switch (state.status) {
        CitizenTicketsStatus.loading => SharedTicketLoadingList(
          padding: EdgeInsets.fromLTRB(horizontalInset, 4, horizontalInset, 20),
        ),
        CitizenTicketsStatus.error => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(horizontalInset, 4, horizontalInset, 20),
          children: [
            CleanOpsErrorState(
              title: 'Unable to load tickets',
              message: state.errorMessage ?? 'Please try again.',
              onRetry: context.read<CitizenTicketsCubit>().retry,
            ),
          ],
        ),
        CitizenTicketsStatus.empty => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(horizontalInset, 4, horizontalInset, 20),
          children: const [
            CleanOpsEmptyState(
              icon: Icons.confirmation_number_outlined,
              title: 'No tickets yet',
              message:
                  'Need help with a report or found an app issue? Tap New Ticket above.',
            ),
          ],
        ),
        CitizenTicketsStatus.loaded => ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(horizontalInset, 4, horizontalInset, 24),
          itemCount: state.tickets.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final ticket = state.tickets[index];
            final reports = ticket.reportId == null
                ? const []
                : state.availableReports
                      .where((item) => item.id == ticket.reportId)
                      .toList();
            return CitizenTicketCard(
              ticket: ticket,
              createdLabel: ticket.resolvedAt != null
                  ? formatRelativeTime(ticket.resolvedAt!, prefix: 'Resolved')
                  : formatRelativeTime(ticket.createdAt, prefix: 'Created'),
              linkedReportTitle: reports.isEmpty
                  ? null
                  : reports.first.displayTitle,
              onEdit: ticket.canEdit ? () => onEdit(ticket) : null,
              onDelete: ticket.canDelete ? () => onDelete(ticket.id) : null,
              onConfirmResolution: ticket.canConfirmResolution
                  ? () => onConfirmResolution(ticket.id)
                  : null,
              onReopenResolution: ticket.canConfirmResolution
                  ? () => onReopenResolution(ticket.id)
                  : null,
            );
          },
        ),
      },
    ),
  );
}
