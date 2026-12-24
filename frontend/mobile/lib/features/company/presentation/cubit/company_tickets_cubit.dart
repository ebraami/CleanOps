import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:clean_ops/features/company/data/models/company_ticket.dart';
import 'package:clean_ops/features/company/data/repositories/company_manager_repository.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';
import 'company_tickets_state.dart';

class CompanyTicketsCubit extends Cubit<CompanyTicketsState> {
  CompanyTicketsCubit(this._repository) : super(const CompanyTicketsState());
  final CompanyManagerRepository _repository;
  StreamSubscription<void>? _changesSubscription;
  Future<void> loadTickets() async {
    emit(
      state.copyWith(
        status: CompanyTicketsStatus.loading,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );
    await _fetchTickets();
    _listenToChanges();
  }

  Future<void> refresh() async {
    await _fetchTickets();
  }

  Future<bool> _fetchTickets() async {
    try {
      final tickets = await _repository.getEscalatedTickets();
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: tickets.isEmpty
              ? CompanyTicketsStatus.empty
              : CompanyTicketsStatus.success,
          tickets: tickets,
          clearError: true,
        ),
      );
      return true;
    } on CompanyManagerException catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: CompanyTicketsStatus.failure,
          errorCode: error.code,
          errorMessage: error.message,
        ),
      );

      return false;
    } catch (_) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          status: CompanyTicketsStatus.failure,
          errorMessage: 'Could not load tickets. Please try again.',
        ),
      );

      return false;
    }
  }

  Future<bool> resolveTicket({
    required String ticketId,
    required String resolutionNote,
  }) async {
    final note = resolutionNote.trim();

    if (note.isEmpty) {
      emit(
        state.copyWith(
          clearSuccessMessage: true,
          errorMessage: 'Please enter a resolution note.',
        ),
      );
      return false;
    }

    final ticket = _findTicket(ticketId);

    if (ticket == null || !ticket.canResolve) {
      emit(
        state.copyWith(
          clearSuccessMessage: true,
          errorCode: 'INVALID_TICKET',
          errorMessage: 'This ticket cannot be resolved.',
        ),
      );
      return false;
    }

    emit(
      state.copyWith(
        isResolving: true,
        processingTicketId: ticketId,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );

    try {
      await _repository.resolveTicket(ticketId: ticketId, resolutionNote: note);

      if (isClosed) return false;

      final refreshed = await _fetchTickets();

      if (isClosed) return false;

      emit(
        state.copyWith(
          isResolving: false,
          clearProcessingTicketId: true,
          successMessage: refreshed
              ? 'Ticket resolved successfully.'
              : 'Ticket resolved, but the list could not be refreshed.',
        ),
      );

      return true;
    } on CompanyManagerException catch (error) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          isResolving: false,
          clearProcessingTicketId: true,
          errorCode: error.code,
          errorMessage: error.message,
        ),
      );

      return false;
    } catch (_) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          isResolving: false,
          clearProcessingTicketId: true,
          errorMessage: 'Could not resolve ticket. Please try again.',
        ),
      );

      return false;
    }
  }

  CompanyTicket? _findTicket(String ticketId) {
    for (final ticket in state.tickets) {
      if (ticket.id == ticketId) {
        return ticket;
      }
    }

    return null;
  }

  void selectTicket(CompanyTicket ticket) {
    emit(
      state.copyWith(
        selectedTicket: ticket,
        clearError: true,
        clearSuccessMessage: true,
      ),
    );
  }

  void clearSelectedTicket() {
    emit(state.copyWith(clearSelectedTicket: true));
  }

  void clearMessages() {
    emit(state.copyWith(clearError: true, clearSuccessMessage: true));
  }

  void _listenToChanges() {
    _changesSubscription ??= _repository.watchChanges().listen((_) {
      if (!isClosed) {
        refresh();
      }
    });
  }

  @override
  Future<void> close() async {
    await _changesSubscription?.cancel();
    return super.close();
  }
}
