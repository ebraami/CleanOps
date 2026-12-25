import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';

enum CitizenTicketsStatus { loading, loaded, empty, error }

class CitizenTicketsState {
  const CitizenTicketsState({
    this.status = CitizenTicketsStatus.loading,
    this.tickets = const [],
    this.availableReports = const [],
    this.isBusy = false,
    this.errorMessage,
  });

  final CitizenTicketsStatus status;
  final List<CitizenTicket> tickets;
  final List<CitizenReport> availableReports;
  final bool isBusy;
  final String? errorMessage;

  CitizenTicketsState copyWith({
    CitizenTicketsStatus? status,
    List<CitizenTicket>? tickets,
    List<CitizenReport>? availableReports,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
  }) => CitizenTicketsState(
    status: status ?? this.status,
    tickets: tickets ?? this.tickets,
    availableReports: availableReports ?? this.availableReports,
    isBusy: isBusy ?? this.isBusy,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}
