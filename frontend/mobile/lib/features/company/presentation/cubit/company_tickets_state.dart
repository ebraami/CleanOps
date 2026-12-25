import 'package:clean_ops/features/company/data/models/company_ticket.dart';

enum CompanyTicketsStatus { initial, loading, success, empty, failure }

class CompanyTicketsState {
  const CompanyTicketsState({
    this.status = CompanyTicketsStatus.initial,
    this.tickets = const [],
    this.selectedTicket,
    this.isResolving = false,
    this.processingTicketId,
    this.errorCode,
    this.errorMessage,
    this.successMessage,
  });

  final CompanyTicketsStatus status;
  final List<CompanyTicket> tickets;
  final CompanyTicket? selectedTicket;

  final bool isResolving;
  final String? processingTicketId;

  final String? errorCode;
  final String? errorMessage;
  final String? successMessage;

  bool get isLoading => status == CompanyTicketsStatus.loading;

  bool get hasTickets => tickets.isNotEmpty;

  bool get hasError => status == CompanyTicketsStatus.failure;

  int get escalatedTicketsCount => tickets.length;

  bool get isProcessing => isResolving;

  CompanyTicketsState copyWith({
    CompanyTicketsStatus? status,
    List<CompanyTicket>? tickets,
    CompanyTicket? selectedTicket,
    bool clearSelectedTicket = false,
    bool? isResolving,
    String? processingTicketId,
    bool clearProcessingTicketId = false,
    String? errorCode,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccessMessage = false,
  }) {
    return CompanyTicketsState(
      status: status ?? this.status,
      tickets: tickets ?? this.tickets,
      selectedTicket: clearSelectedTicket
          ? null
          : selectedTicket ?? this.selectedTicket,
      isResolving: isResolving ?? this.isResolving,
      processingTicketId: clearProcessingTicketId
          ? null
          : processingTicketId ?? this.processingTicketId,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      successMessage: clearSuccessMessage
          ? null
          : successMessage ?? this.successMessage,
    );
  }
}
