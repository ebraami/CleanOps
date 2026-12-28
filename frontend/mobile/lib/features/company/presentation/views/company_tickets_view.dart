import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_tickets_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_tickets_state.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/navigation/company_bottom_nav.dart';

import 'widgets/tickets/company_tickets_header.dart';
import 'widgets/tickets/company_ticket_card.dart';
import 'widgets/tickets/company_tickets_empty_state.dart';
import 'widgets/tickets/company_tickets_error_state.dart';
import 'widgets/tickets/company_resolve_ticket_sheet.dart';

class CompanyTicketsView extends StatelessWidget {
  const CompanyTicketsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CompanyUiTokens.background,
      body: SafeArea(
        child: BlocConsumer<CompanyTicketsCubit, CompanyTicketsState>(
          listener: (context, state) {
            if (state.successMessage != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(state.successMessage!),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: CompanyUiTokens.success,
                  ),
                );
              context.read<CompanyTicketsCubit>().clearMessages();
            } else if (state.errorMessage != null &&
                state.selectedTicket == null) {
              // Sheet errors show inline inside CompanyResolveTicketSheet (#158).
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(state.errorMessage!),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: CompanyUiTokens.error,
                  ),
                );
              context.read<CompanyTicketsCubit>().clearMessages();
            }
          },
          builder: (context, state) {
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 16),
                  child: CompanyTicketsHeader(),
                ),
                Expanded(child: _buildContent(context, state)),
                CompanyBottomNav(
                  currentIndex: 4,
                  onTap: (index) {
                    switch (index) {
                      case 0:
                        context.go('/company/dashboard');
                        break;
                      case 1:
                        context.go('/company/profile');
                        break;
                      case 2:
                        context.go('/company/staff');
                        break;
                      case 3:
                        context.go('/company/teams-areas');
                        break;
                      case 4:
                        break;
                    }
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, CompanyTicketsState state) {
    final cubit = context.read<CompanyTicketsCubit>();

    if (state.isLoading && !state.hasTickets) {
      return const Center(
        child: CircularProgressIndicator(color: CompanyUiTokens.orange),
      );
    }

    if (state.hasError && !state.hasTickets) {
      return CompanyTicketsErrorState(
        message: state.errorMessage ?? 'Could not load tickets.',
        onRetry: cubit.loadTickets,
      );
    }

    if (state.status == CompanyTicketsStatus.empty ||
        (!state.hasTickets && !state.isLoading)) {
      return CompanyTicketsEmptyState(onRefresh: cubit.refresh);
    }

    return RefreshIndicator(
      color: CompanyUiTokens.orange,
      onRefresh: cubit.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        itemCount: state.tickets.length,
        separatorBuilder: (context, index) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final ticket = state.tickets[index];

          return CompanyTicketCard(
            ticket: ticket,
            onResolve: () async {
              cubit.selectTicket(ticket);

              await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                useSafeArea: true,
                builder: (_) {
                  return BlocProvider.value(
                    value: cubit,
                    child: CompanyResolveTicketSheet(ticket: ticket),
                  );
                },
              );

              if (!cubit.isClosed) {
                cubit.clearSelectedTicket();
              }
            },
          );
        },
      ),
    );
  }
}
