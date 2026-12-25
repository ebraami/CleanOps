import 'package:equatable/equatable.dart';

/// Mirrors the backend `UserView` embedded in `AssignmentView`.
class SharedUserReference extends Equatable {
  const SharedUserReference({required this.id, required this.fullName});

  final String id;
  final String fullName;

  SharedUserReference copyWith({String? id, String? fullName}) {
    return SharedUserReference(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
    );
  }

  @override
  List<Object?> get props => [id, fullName];
}
