import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:cleanops_admin_web/widgets/admin_shell.dart';
import 'package:flutter/material.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({required this.session, super.key});

  final AdminSession session;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  bool _loading = true;
  ApiFailure? _error;
  List<WasteCategory> _categories = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final active = await widget.session.api.listCategories();
      if (!mounted) return;
      setState(() {
        _categories = active;
        _loading = false;
      });
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = const ApiFailure(
          code: 'LOAD_ERROR',
          message: 'Could not load waste categories. Please retry.',
        );
        _loading = false;
      });
    }
  }

  Future<void> _openEditor({WasteCategory? existing}) async {
    final saved = await showDialog<WasteCategory>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CategoryEditorDialog(
        session: widget.session,
        existing: existing,
      ),
    );

    if (saved == null || !mounted) return;
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          existing == null ? 'Category created' : 'Category updated',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      session: widget.session,
      currentPath: '/admin/categories',
      title: 'Waste Categories',
      subtitle: 'Manage the canonical YOLOv8 waste classes used for AI triage',
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh, size: 17),
          label: const Text('Refresh'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : () => _openEditor(),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('New Category'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            ErrorBanner(
              title: _error!.code,
              message: _error!.message,
              onRetry: _load,
            ),
            const SizedBox(height: 16),
          ],
          const WarningCallout(
            title: 'AI Classification Mapping',
            message:
                'Renaming or deactivating a category changes the live YOLOv8 AI class mapping used for new reports.',
          ),
          const SizedBox(height: 16),
          AdminCard(
            padding: EdgeInsets.zero,
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: [
                        SkeletonBox(height: 48),
                        SizedBox(height: 10),
                        SkeletonBox(height: 48),
                        SizedBox(height: 10),
                        SkeletonBox(height: 48),
                      ],
                    ),
                  )
                : _categories.isEmpty
                ? const EmptyPanel(
                    icon: Icons.category_outlined,
                    title: 'No categories found',
                    subtitle: 'Add a waste category to configure AI mapping.',
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(
                            AdminColors.canvas,
                          ),
                          columns: const [
                            DataColumn(label: Text('Category Name')),
                            DataColumn(label: Text('Description')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Actions')),
                          ],
                          rows: [
                            for (final cat in _categories)
                              DataRow(
                                cells: [
                                  DataCell(
                                    Text(
                                      cat.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.navy,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Tooltip(
                                      message: cat.description.trim().isEmpty
                                          ? 'No description'
                                          : cat.description,
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 420,
                                        ),
                                        child: Text(
                                          cat.description.trim().isEmpty
                                              ? '—'
                                              : cat.description,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    StatusBadge(
                                      label: cat.active ? 'ACTIVE' : 'INACTIVE',
                                    ),
                                  ),
                                  DataCell(
                                    TextButton(
                                      onPressed: () =>
                                          _openEditor(existing: cat),
                                      child: const Text('Edit'),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CategoryEditorDialog extends StatefulWidget {
  const _CategoryEditorDialog({required this.session, this.existing});

  final AdminSession session;
  final WasteCategory? existing;

  @override
  State<_CategoryEditorDialog> createState() => _CategoryEditorDialogState();
}

class _CategoryEditorDialogState extends State<_CategoryEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late bool _active;
  String? _nameError;
  bool _saving = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _descController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
    _active = widget.existing?.active ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    if (name.isEmpty || name.length > 100) {
      setState(() => _nameError = 'Name is required (max 100 characters)');
      return;
    }
    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final desc = _descController.text.trim();
      final result = widget.existing == null
          ? await widget.session.api.createCategory(
              name: name,
              description: desc.isEmpty ? null : desc,
              active: _active,
            )
          : await widget.session.api.updateCategory(
              widget.existing!.id,
              name: name,
              description: desc,
              active: _active,
            );
      if (mounted) Navigator.pop(context, result);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = '${failure.code}: ${failure.message}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = 'Unexpected error while saving category.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(
        existing == null ? 'New Waste Category' : 'Edit Waste Category',
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_submitError != null) ...[
              ErrorBanner(title: 'Save failed', message: _submitError!),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _nameController,
              maxLength: 100,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: 'Name *',
                hintText: 'e.g. Plastic',
                errorText: _nameError,
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              maxLines: 3,
              maxLength: 2000,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'Describe waste items mapped to this class…',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Active',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Included in the live YOLOv8 classification mapping',
                style: TextStyle(fontSize: 12),
              ),
              value: _active,
              activeTrackColor: AdminColors.success,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _active = value),
            ),
            if (existing != null && existing.active && !_active) ...[
              const SizedBox(height: 8),
              const WarningCallout(
                message:
                    'Deactivating removes this category from the YOLOv8 mapping for new reports. Existing reports keep their category.',
              ),
            ],
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save Category'),
        ),
      ],
    );
  }
}
