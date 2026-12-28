import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/core/widgets/max_width_box.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_bottom_nav.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_cubit.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_state.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/citizen_ticket_card.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_delete_dialog.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_empty_state.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_form_sheet.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_loading_card.dart';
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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Ticket deleted.')));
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
    final success = await context.read<CitizenTicketsCubit>().confirmResolution(
      id,
    );
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Resolution confirmed.')));
    } else {
      _showActionError();
    }
  }

  void _showActionError() {
    final message = context.read<CitizenTicketsCubit>().state.errorMessage;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message ?? 'The action could not be completed.')),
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
                    padding: EdgeInsets.fromLTRB(inset, 26, inset, 12),
                    child: _TicketsHeader(onNewTicket: () => _showForm()),
                  ),
                  Expanded(
                    child: _TicketsBody(
                      horizontalInset: inset,
                      onEdit: (ticket) => _showForm(ticket: ticket),
                      onDelete: _deleteTicket,
                      onConfirmResolution: _confirmResolution,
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

class _TicketsHeader extends StatelessWidget {
  const _TicketsHeader({required this.onNewTicket});

  final VoidCallback onNewTicket;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Support & Tickets', style: AppTextStyles.screenTitle),
      const SizedBox(height: 4),
      Row(
        children: [
          Expanded(
            child: Text(
              'Help with a report or the app',
              style: AppTextStyles.subtitle,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 128,
            height: 40,
            child: FilledButton.icon(
              onPressed: onNewTicket,
              icon: const Icon(Icons.add, size: 20),
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('New Ticket'),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: const StadiumBorder(),
                elevation: 4,
                shadowColor: AppColors.orangeGlow,
                textStyle: AppTextStyles.caption.copyWith(
                  color: AppColors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _TicketsBody extends StatelessWidget {
  const _TicketsBody({
    required this.horizontalInset,
    required this.onEdit,
    required this.onDelete,
    required this.onConfirmResolution,
  });

  final double horizontalInset;
  final ValueChanged<CitizenTicket?> onEdit;
  final ValueChanged<String> onDelete;
  final ValueChanged<String> onConfirmResolution;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CitizenTicketsCubit, CitizenTicketsState>(
    builder: (context, state) {
      final Widget content = RefreshIndicator(
        color: AppColors.orange,
        onRefresh: context.read<CitizenTicketsCubit>().refresh,
        child: switch (state.status) {
          CitizenTicketsStatus.loading => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(horizontalInset, 2, horizontalInset, 20),
            children: const [
              TicketLoadingCard(),
              TicketLoadingCard(),
              TicketLoadingCard(),
            ],
          ),
          CitizenTicketsStatus.error => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(horizontalInset, 2, horizontalInset, 20),
            children: [
              ErrorBanner(
                title: 'Unable to load tickets',
                message: state.errorMessage ?? 'Please try again.',
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: context.read<CitizenTicketsCubit>().retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
          CitizenTicketsStatus.empty => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(horizontalInset, 2, horizontalInset, 20),
            children: const [TicketEmptyState()],
          ),
          CitizenTicketsStatus.loaded => ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(horizontalInset, 2, horizontalInset, 20),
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
                createdLabel: _createdLabel(ticket.createdAt),
                linkedReportTitle: reports.isEmpty
                    ? null
                    : reports.first.displayTitle,
                onEdit: ticket.canEdit ? () => onEdit(ticket) : null,
                onDelete: ticket.canDelete ? () => onDelete(ticket.id) : null,
                onConfirmResolution: ticket.canConfirmResolution
                    ? () => onConfirmResolution(ticket.id)
                    : null,
              );
            },
          ),
        },
      );
      return content;
    },
  );

  String _createdLabel(DateTime createdAt) {
    final elapsed = DateTime.now().difference(createdAt);
    if (elapsed.inMinutes < 1) return 'Created just now';
    if (elapsed.inHours < 1) return 'Created ${elapsed.inMinutes} min ago';
    if (elapsed.inDays < 1) {
      final hours = elapsed.inHours;
      return 'Created $hours ${hours == 1 ? 'hour' : 'hours'} ago';
    }
    final days = elapsed.inDays;
    return 'Created $days ${days == 1 ? 'day' : 'days'} ago';
  }
}
