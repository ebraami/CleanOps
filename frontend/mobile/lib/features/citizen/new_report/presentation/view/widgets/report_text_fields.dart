import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class ReportTextFields extends StatefulWidget {
  const ReportTextFields({
    required this.address,
    required this.description,
    required this.enabled,
    required this.onAddressChanged,
    required this.onDescriptionChanged,
    super.key,
  });

  final String address;
  final String description;
  final bool enabled;
  final ValueChanged<String> onAddressChanged;
  final ValueChanged<String> onDescriptionChanged;

  @override
  State<ReportTextFields> createState() => _ReportTextFieldsState();
}

class _ReportTextFieldsState extends State<ReportTextFields> {
  late final _address = TextEditingController(text: widget.address);
  late final _description = TextEditingController(text: widget.description);

  @override
  void didUpdateWidget(covariant ReportTextFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync reverse-geocoded GPS address into the field without moving cursor unnecessarily.
    if (widget.address != oldWidget.address &&
        widget.address != _address.text) {
      _address.value = TextEditingValue(
        text: widget.address,
        selection: TextSelection.collapsed(offset: widget.address.length),
      );
    }
    if (widget.description != oldWidget.description &&
        widget.description != _description.text) {
      _description.value = TextEditingValue(
        text: widget.description,
        selection: TextSelection.collapsed(offset: widget.description.length),
      );
    }
  }

  @override
  void dispose() {
    _address.dispose();
    _description.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String hint, IconData icon, {bool multiline = false}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: AppTextStyles.inputPlaceholder,
        prefixIcon: multiline
            ? Align(
                alignment: Alignment.topCenter,
                widthFactor: 1,
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Icon(icon, color: AppColors.muted),
                ),
              )
            : Icon(icon, color: AppColors.muted),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        controller: _address,
        enabled: widget.enabled,
        maxLength: 255,
        onChanged: widget.onAddressChanged,
        decoration: _decoration(
          'Street / landmark (optional)',
          Icons.location_on_outlined,
        ),
      ),
      const SizedBox(height: 12),
      Text('ADDITIONAL NOTES (OPTIONAL)', style: AppTextStyles.sectionLabel),
      const SizedBox(height: 8),
      TextFormField(
        controller: _description,
        enabled: widget.enabled,
        maxLength: 2000,
        minLines: 2,
        maxLines: 4,
        textAlignVertical: TextAlignVertical.top,
        onChanged: widget.onDescriptionChanged,
        decoration: _decoration(
          'e.g., Overflowing bin near school gate',
          Icons.edit_outlined,
          multiline: true,
        ),
      ),
    ],
  );
}
