import 'package:clean_ops/features/citizen/home/data/models/citizen_home_data.dart';
import 'package:equatable/equatable.dart';

enum CitizenHomeStatus { loading, loaded, error }

class CitizenHomeState extends Equatable {
  const CitizenHomeState({
    this.status = CitizenHomeStatus.loading,
    this.data,
    this.errorMessage,
  });

  final CitizenHomeStatus status;
  final CitizenHomeData? data;
  final String? errorMessage;

  CitizenHomeState copyWith({
    CitizenHomeStatus? status,
    CitizenHomeData? data,
    String? errorMessage,
  }) => CitizenHomeState(
    status: status ?? this.status,
    data: data ?? this.data,
    errorMessage: errorMessage,
  );

  @override
  List<Object?> get props => [status, data, errorMessage];
}
