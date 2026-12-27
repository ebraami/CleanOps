import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:cleanops_admin_web/widgets/admin_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({required this.session, super.key});

  final AdminSession session;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;
  ApiFailure? _error;

  @override
  void initState() {
    super.initState();
    final user = widget.session.user;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _nameController.addListener(_onChanged);
    _phoneController.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _dirty {
    final user = widget.session.user;
    if (user == null) return false;
    return _nameController.text.trim() != user.fullName ||
        _phoneController.text.trim() != (user.phone ?? '');
  }

  Future<void> _save() async {
    if (_saving || !_dirty) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final updated = await widget.session.api.updateMe(
        fullName: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
      );
      widget.session.updateUser(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = const ApiFailure(
          code: 'UPDATE_FAILED',
          message: 'Could not update profile. Please retry.',
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user;
    return AdminShell(
      session: widget.session,
      currentPath: '/admin/profile',
      title: 'Admin Profile',
      subtitle: 'Manage your Platform Administrator account details',
      child: user == null
          ? const SizedBox.shrink()
          : LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 820;
                final identityCard = AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: AdminColors.navy,
                            child: Text(
                              user.initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.fullName,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AdminColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    StatusBadge(label: user.role),
                                    StatusBadge(label: user.accountStatus),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 28),
                      _IdentityRow('Email', user.email),
                      _IdentityRow('Auth Provider', user.authProvider),
                      _IdentityRow('Role', user.role),
                      _IdentityRow('Account Status', user.accountStatus),
                      const Divider(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AdminColors.error,
                            side: const BorderSide(color: AdminColors.error),
                          ),
                          onPressed: () {
                            widget.session.signOut();
                            context.go('/admin/login');
                          },
                          icon: const Icon(Icons.logout_outlined, size: 18),
                          label: const Text('Log Out'),
                        ),
                      ),
                    ],
                  ),
                );

                final editCard = AdminCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Edit Details',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.navy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Email is read-only. Platform Admin accounts cannot be deleted from this console.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AdminColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (_error != null) ...[
                          ErrorBanner(
                            title: _error!.code,
                            message: _error!.message,
                          ),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          controller: _nameController,
                          enabled: !_saving,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                          ),
                          validator: (value) {
                            final trimmed = (value ?? '').trim();
                            if (trimmed.length < 2) {
                              return 'Full name must be at least 2 characters';
                            }
                            if (trimmed.length > 150) {
                              return 'Full name must be at most 150 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          enabled: !_saving,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          maxLength: 30,
                          decoration: const InputDecoration(
                            labelText: 'Phone (optional)',
                            hintText: '+20 100 000 0000',
                          ),
                          validator: (value) {
                            final t = (value ?? '').trim();
                            if (t.length > 30) {
                              return 'Phone must be at most 30 characters';
                            }
                            if (t.isNotEmpty &&
                                !RegExp(r'^[+0-9()\-\s]{6,30}$').hasMatch(t)) {
                              return 'Enter a valid phone number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          initialValue: user.email,
                          enabled: false,
                          decoration: const InputDecoration(
                            labelText: 'Email (read-only)',
                          ),
                        ),
                        const SizedBox(height: 22),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: (!_dirty || _saving) ? null : _save,
                            child: _saving
                                ? const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AdminColors.navy,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text('Saving…'),
                                    ],
                                  )
                                : const Text('Save Changes'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                if (stacked) {
                  return Column(
                    children: [
                      identityCard,
                      const SizedBox(height: 20),
                      editCard,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: identityCard),
                    const SizedBox(width: 20),
                    Expanded(flex: 3, child: editCard),
                  ],
                );
              },
            ),
    );
  }
}

class _IdentityRow extends StatelessWidget {
  const _IdentityRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AdminColors.textMuted,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AdminColors.navy,
            ),
          ),
        ),
      ],
    ),
  );
}
