import 'dart:async';

import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/home/presentation/cubit/citizen_home_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenHomeCubit extends Cubit<CitizenHomeState> {
  CitizenHomeCubit(this._repository) : super(const CitizenHomeState()) {
    _subscription = _repository.changes.listen((_) => load());
  }

  final CitizenHomeRepository _repository;
  late final StreamSubscription<void> _subscription;
  int _loadVersion = 0;

  Future<void> load() async {
    if (isClosed) return;
    final version = ++_loadVersion;
    emit(const CitizenHomeState(status: CitizenHomeStatus.loading));
    try {
      final data = await _repository.loadHomeData();
      if (isClosed || version != _loadVersion) return;
      emit(CitizenHomeState(status: CitizenHomeStatus.loaded, data: data));
    } catch (_) {
      if (isClosed || version != _loadVersion) return;
      emit(
        const CitizenHomeState(
          status: CitizenHomeStatus.error,
          errorMessage:
              'We couldn’t load your area overview. Please try again.',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
