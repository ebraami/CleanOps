import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_state.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_state.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_delete_dialog.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_form_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenProfileViewBody extends StatefulWidget {
  const CitizenProfileViewBody({
    required this.user,
    this.onSave,
    this.onLogout,
    this.onDeleteAccount,
    this.isSaving = false,
    this.isDeleting = false,
    this.errorMessage,
    super.key,
  });

  final ProfileDisplayData user;
  final void Function(String fullName, String phone)? onSave;
  final VoidCallback? onLogout, onDeleteAccount;
  final bool isSaving, isDeleting;
  final String? errorMessage;

  @override
  State<CitizenProfileViewBody> createState() => _CitizenProfileViewBodyState();
}

class _CitizenProfileViewBodyState extends State<CitizenProfileViewBody> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.fullName);
    _phoneController = TextEditingController(text: widget.user.phone ?? '');
  }

  @override
  void didUpdateWidget(covariant CitizenProfileViewBody oldWidget) {
    super.didUpdateWidget(oldWidget);

    final previousUser = oldWidget.user;
    final currentUser = widget.user;

    final profileChanged =
        previousUser.fullName != currentUser.fullName ||
        previousUser.phone != currentUser.phone ||
        previousUser.email != currentUser.email ||
        previousUser.role != currentUser.role;

    if (!profileChanged) return;

    final cubit = context.read<ProfileCubit>();
    final draftWasDirty = cubit.state.hasEdits;

    final identityChanged =
        previousUser.email != currentUser.email ||
        previousUser.role != currentUser.role;

    cubit.synchronizeUser(currentUser);

    if (!draftWasDirty || identityChanged) {
      _nameController.text = cubit.state.fullName;
      _phoneController.text = cubit.state.phone;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    final formIsValid = _formKey.currentState?.validate() ?? false;
    final cubitIsValid = context.read<ProfileCubit>().validateDraft();

    if (formIsValid && cubitIsValid) {
      widget.onSave?.call(
        _nameController.text.trim(),
        _phoneController.text.trim(),
      );
    }
  }

  void _deleteAccount() {
    context.read<DeleteAccountCubit>().deleteAccount();
  }

  void _onDeleteSuccess() {
    if (widget.onDeleteAccount != null) {
      widget.onDeleteAccount!.call();
    } else {
      widget.onLogout?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DeleteAccountCubit, DeleteAccountState>(
      listener: (context, deleteState) {
        if (deleteState.status == DeleteAccountStatus.success) {
          _onDeleteSuccess();
        }

        if (deleteState.status == DeleteAccountStatus.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                deleteState.errorMessage ??
                    'Unable to delete your account. Please try again.',
              ),
            ),
          );
        }
      },
      builder: (context, deleteState) {
        return BlocBuilder<ProfileCubit, ProfileState>(
          builder: (context, state) {
            return ProfileFormContent(
              formKey: _formKey,
              user: widget.user,
              nameController: _nameController,
              phoneController: _phoneController,
              hasEdits: state.hasEdits,
              isSaving: widget.isSaving,
              isDeleting:
                  widget.isDeleting ||
                  deleteState.status == DeleteAccountStatus.loading,
              errorMessage: widget.errorMessage,
              onFormChanged: () => context.read<ProfileCubit>().updateDraft(
                fullName: _nameController.text,
                phone: _phoneController.text,
              ),
              onSave: _save,
              onLogout: widget.onLogout ?? () {},
              onDeleteTap: () {
                final deleteCubit = context.read<DeleteAccountCubit>();
                deleteCubit.reset();
                showProfileDeleteDialog(
                  context,
                  deleteCubit: deleteCubit,
                  onConfirm: _deleteAccount,
                );
              },
            );
          },
        );
      },
    );
  }
}
