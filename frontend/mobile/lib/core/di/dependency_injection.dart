import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';

typedef DependencyFactory<T extends Object> = T Function(Object? argument);

/// Lightweight factory registry for feature dependencies.
///
/// Register factories in [configureDependencies] and resolve them with
/// [get]. Factories return a new instance on each call.
class DependencyInjection {
  DependencyInjection();

  static final DependencyInjection instance = DependencyInjection();

  final Map<Type, Object Function(Object? argument)> _factories = {};

  void registerFactory<T extends Object>(DependencyFactory<T> factory) {
    if (_factories.containsKey(T)) {
      throw StateError('A factory for $T is already registered.');
    }
    _factories[T] = (argument) => factory(argument);
  }

  T get<T extends Object>({Object? argument}) {
    var factory = _factories[T];
    if (factory == null) {
      configureDependencies(this);
      factory = _factories[T];
    }
    if (factory == null) {
      throw StateError('No factory is registered for $T.');
    }
    return factory(argument) as T;
  }

  bool isRegistered<T extends Object>() => _factories.containsKey(T);
}

/// Registers the application's existing feature Cubits.
///
/// Add new feature factories here; keep API clients and repositories out until
/// the application actually implements them.
void configureDependencies([DependencyInjection? container]) {
  final registry = container ?? DependencyInjection.instance;
  if (!registry.isRegistered<LoginFormCubit>()) {
    registry.registerFactory<LoginFormCubit>((_) => LoginFormCubit());
  }
  if (!registry.isRegistered<CitizenSignupCubit>()) {
    registry.registerFactory<CitizenSignupCubit>((_) => CitizenSignupCubit());
  }
  if (!registry.isRegistered<ProfileCubit>()) {
    registry.registerFactory<ProfileCubit>((argument) {
      if (argument is! ProfileDisplayData) {
        throw ArgumentError.value(
          argument,
          'argument',
          'ProfileCubit requires a ProfileDisplayData value.',
        );
      }
      return ProfileCubit(argument);
    });
  }
  if (!registry.isRegistered<CompanyApplicationCubit>()) {
    registry.registerFactory<CompanyApplicationCubit>(
      (_) => CompanyApplicationCubit(),
    );
  }
}
