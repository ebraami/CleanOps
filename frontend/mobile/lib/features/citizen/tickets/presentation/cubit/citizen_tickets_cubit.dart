import 'dart:async';

import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenTicketsCubit extends Cubit<CitizenTicketsState> {
  CitizenTicketsCubit(this._repository, this._reportsRepository)
    : super(const CitizenTicketsState());

  final CitizenTicketsRepository _repository;
  final CitizenReportsRepository _reportsRepository;

  void clearError() {
    if (isClosed || state.errorMessage == null) return;
    emit(state.copyWith(clearError: true));
  }

  String? validateTicketType(CitizenTicketType? type) =>
      _repository.validateTicketType(type);

  String? validateReportId(CitizenTicketType? type, String? reportId) {
    final error = _repository.validateReportId(type, reportId);
    if (error != null) return error;
    if (type == CitizenTicketType.reportIssue &&
        !state.availableReports.any(
          (report) =>
              report.id == reportId &&
              report.status != CitizenReportStatus.cancelled,
        )) {
      return 'Choose one of your available reports.';
    }
    return null;
  }

  String? validateSubject(String value) => _repository.validateSubject(value);

  String? validateDescription(String value) =>
      _repository.validateDescription(value);

  void load() {
    if (isClosed) return;
    emit(
      state.copyWith(status: CitizenTicketsStatus.loading, clearError: true),
    );
    if (!_repository.hasRemote) {
      _refresh();
      return;
    }
    unawaited(_refreshRemote());
  }

  Future<void> _refreshRemote() async {
    if (isClosed) return;
    try {
      await Future.wait([
        _repository.refreshFromRemote(),
        if (_reportsRepository.hasRemote)
          _reportsRepository.refreshFromRemote(notify: false),
      ]);
      if (isClosed) return;
      _emitSnapshot(isBusy: false);
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: CitizenTicketsStatus.error,
          isBusy: false,
          errorMessage: 'Tickets could not be loaded. Please retry.',
        ),
      );
    }
  }

  void retry() => load();

  Future<void> refresh() async {
    if (isClosed) return;
    if (!_repository.hasRemote) {
      _refresh();
      return;
    }
    await _refreshRemote();
  }

  Future<bool> createTicket({
    required CitizenTicketType? ticketType,
    required String subject,
    required String description,
    String? reportId,
  }) async {
    if (isClosed || state.isBusy) return false;
    final reportError = validateReportId(ticketType, reportId);
    if (reportError != null) return _reject(reportError);
    emit(state.copyWith(isBusy: true, clearError: true));
    try {
      await _repository.createTicketAsync(
        ticketType: ticketType,
        subject: subject,
        description: description,
        reportId: reportId,
      );
      _refreshAfterMutation();
      return true;
    } on TicketValidationException catch (error) {
      return _reject(error.message);
    } catch (error) {
      return _reject('Ticket could not be created. Please try again.');
    }
  }

  Future<bool> updateTicket({
    required String id,
    required String subject,
    required String description,
  }) async {
    if (isClosed || state.isBusy) return false;
    emit(state.copyWith(isBusy: true, clearError: true));
    try {
      await _repository.updateTicketAsync(
        id,
        subject: subject,
        description: description,
      );
      _refreshAfterMutation();
      return true;
    } on TicketValidationException catch (error) {
      return _reject(error.message);
    } catch (error) {
      return _reject('Ticket could not be updated. Please try again.');
    }
  }

  Future<bool> cancelTicket(String id) => _runAction(
    id,
    _repository.cancelTicketAsync,
    'Ticket could not be cancelled. Please try again.',
  );

  Future<bool> confirmResolution(String id, {bool confirmed = true}) =>
      _runAction(
        id,
        (ticketId) =>
            _repository.confirmResolutionAsync(ticketId, confirmed: confirmed),
        confirmed
            ? 'Resolution could not be confirmed. Please try again.'
            : 'Ticket could not be reopened. Please try again.',
      );

  Future<bool> _runAction(
    String id,
    Future<Object> Function(String) action,
    String failureMessage,
  ) async {
    if (isClosed || state.isBusy) return false;
    emit(state.copyWith(isBusy: true, clearError: true));
    try {
      await action(id);
      _refreshAfterMutation();
      return true;
    } catch (error) {
      return _reject(failureMessage);
    }
  }

  bool _reject(String message) {
    if (!isClosed) {
      emit(state.copyWith(isBusy: false, errorMessage: message));
    }
    return false;
  }

  void _refreshAfterMutation() {
    if (isClosed) return;
    try {
      _emitSnapshot(isBusy: false);
    } catch (_) {
      emit(
        state.copyWith(
          status: CitizenTicketsStatus.error,
          isBusy: false,
          errorMessage: 'Tickets could not be refreshed. Please retry.',
        ),
      );
    }
  }

  void _refresh() {
    if (isClosed) return;
    try {
      _emitSnapshot(isBusy: false);
    } catch (_) {
      emit(
        state.copyWith(
          status: CitizenTicketsStatus.error,
          isBusy: false,
          errorMessage: 'Tickets could not be loaded. Please retry.',
        ),
      );
    }
  }

  void _emitSnapshot({required bool isBusy}) {
    final tickets = _repository.getTickets();
    final reports = _reportsRepository.getReports();
    emit(
      CitizenTicketsState(
        status: tickets.isEmpty
            ? CitizenTicketsStatus.empty
            : CitizenTicketsStatus.loaded,
        tickets: tickets,
        availableReports: reports,
        isBusy: isBusy,
      ),
    );
  }
}
