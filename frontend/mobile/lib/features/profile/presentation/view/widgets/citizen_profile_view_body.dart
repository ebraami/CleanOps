import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_delete_dialog.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_form_content.dart';
import 'package:flutter/material.dart';

class CitizenProfileViewBody extends StatefulWidget {
  const CitizenProfileViewBody({required this.user, this.onSave, this.onLogout, this.onDeleteAccount, this.isSaving = false, this.isDeleting = false, this.errorMessage, super.key});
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
  late final String _initialName;
  late final String _initialPhone;

  @override
  void initState() {
    super.initState();
    _initialName = widget.user.fullName;
    _initialPhone = widget.user.phone ?? '';
    _nameController = TextEditingController(text: _initialName);
    _phoneController = TextEditingController(text: _initialPhone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _hasEdits => _nameController.text.trim() != _initialName || _phoneController.text.trim() != _initialPhone;

  void _save() {
    if (_formKey.currentState?.validate() ?? false) {
      widget.onSave?.call(_nameController.text.trim(), _phoneController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => ProfileFormContent(
    formKey: _formKey, user: widget.user,
    nameController: _nameController, phoneController: _phoneController,
    hasEdits: _hasEdits, isSaving: widget.isSaving, isDeleting: widget.isDeleting,
    errorMessage: widget.errorMessage, onFormChanged: () => setState(() {}),
    onSave: _save, onLogout: widget.onLogout ?? () {},
    onDeleteTap: () => showProfileDeleteDialog(context, onConfirm: widget.onDeleteAccount ?? () {}),
  );
}