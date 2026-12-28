import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_view.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_error_state.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_loading_view.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Stateful route container that loads `GET /api/v1/users/me`, persists
/// edits via `PATCH /api/v1/users/me`, and cleans up auth tokens on exit.
class CitizenProfileRouteView extends StatefulWidget {
  const CitizenProfileRouteView({
    required this.initialUser,
    required this.userRepository,
    required this.tokenStorage,
    required this.googleIdentityService,
    required this.onSignedOut,
    super.key,
  });

  final ProfileDisplayData initialUser;
  final UserRepository userRepository;
  final TokenStorage tokenStorage;
  final GoogleIdentityService googleIdentityService;
  final VoidCallback onSignedOut;

  @override
  State<CitizenProfileRouteView> createState() =>
      _CitizenProfileRouteViewState();
}

class _CitizenProfileRouteViewState extends State<CitizenProfileRouteView> {
  late ProfileDisplayData _user;
  bool _isInitialLoading = false;
  bool _isSaving = false;
  String? _loadErrorMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _user = widget.initialUser;
    _isInitialLoading = _user.email.isEmpty;
    _refreshFromServer();
  }

  @override
  void didUpdateWidget(covariant CitizenProfileRouteView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialUser.email != widget.initialUser.email ||
        oldWidget.initialUser.fullName != widget.initialUser.fullName ||
        oldWidget.initialUser.phone != widget.initialUser.phone) {
      _user = widget.initialUser;
    }
  }

  Future<void> _refreshFromServer() async {
    if (_user.email.isEmpty && mounted) {
      setState(() {
        _isInitialLoading = true;
        _loadErrorMessage = null;
      });
    }
    try {
      final me = await widget.userRepository.getMe();
      if (!mounted) return;
      setState(() {
        _user = AuthSessionNavigator.toProfileDisplayData(me);
        _isInitialLoading = false;
        _loadErrorMessage = null;
        _errorMessage = null;
      });
    } on DioException catch (error) {
      if (!mounted || _user.email.isNotEmpty) return;
      final parsed = ProblemDetailParser.parse(error);
      setState(() {
        _isInitialLoading = false;
        _loadErrorMessage = parsed?.detail ?? 'Could not load profile details.';
      });
    } catch (_) {
      if (!mounted || _user.email.isNotEmpty) return;
      setState(() {
        _isInitialLoading = false;
        _loadErrorMessage = 'Could not load profile details.';
      });
    }
  }

  Future<void> _handleSave(String fullName, String phone) async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final updated = await widget.userRepository.updateMe(
        fullName: fullName,
        phone: phone,
      );

      if (!mounted) return;
      setState(() {
        _user = AuthSessionNavigator.toProfileDisplayData(updated);
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
    } on DioException catch (error) {
      if (!mounted) return;
      final parsed = ProblemDetailParser.parse(error);
      setState(() {
        _isSaving = false;
        _errorMessage =
            parsed?.detail ?? 'Could not save changes. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not save changes. Please try again.';
      });
    }
  }

  Future<void> _handleSignedOut() async {
    await widget.tokenStorage.deleteAccessToken();
    await widget.googleIdentityService.signOut();
    if (!mounted) return;
    widget.onSignedOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitialLoading && _user.email.isEmpty) {
      return const ProfileLoadingView();
    }
    if (_loadErrorMessage != null && _user.email.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: ProfileErrorState(
            message: _loadErrorMessage!,
            onRetry: _refreshFromServer,
          ),
        ),
      );
    }
    return CitizenProfileView(
      user: _user,
      isSaving: _isSaving,
      errorMessage: _errorMessage,
      onSave: _handleSave,
      onLogout: _handleSignedOut,
      onDeleteAccount: _handleSignedOut,
    );
  }
}
