import 'package:equatable/equatable.dart';

/// Mirrors the backend `TeamResponse`.
class SharedTeam extends Equatable {
  const SharedTeam({
    required this.id,
    required this.companyId,
    required this.opsManagerId,
    required this.name,
    required this.active,
    required this.activeCleanersCount,
    required this.createdAt,
    this.maxMembers,
  });

  final String id;
  final String companyId;
  final String opsManagerId;
  final String name;
  final int? maxMembers;
  final bool active;
  final int activeCleanersCount;
  final DateTime createdAt;

  SharedTeam copyWith({
    String? id,
    String? companyId,
    String? opsManagerId,
    String? name,
    int? maxMembers,
    bool? active,
    int? activeCleanersCount,
    DateTime? createdAt,
  }) {
    return SharedTeam(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      opsManagerId: opsManagerId ?? this.opsManagerId,
      name: name ?? this.name,
      maxMembers: maxMembers ?? this.maxMembers,
      active: active ?? this.active,
      activeCleanersCount: activeCleanersCount ?? this.activeCleanersCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    companyId,
    opsManagerId,
    name,
    maxMembers,
    active,
    activeCleanersCount,
    createdAt,
  ];
}
