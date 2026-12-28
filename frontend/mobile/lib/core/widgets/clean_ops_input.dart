import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/clean_ops_input_prefix_icon.dart';
import 'package:clean_ops/core/widgets/clean_ops_password_toggle.dart';
import 'package:flutter/material.dart';

class CleanOpsInput extends StatefulWidget {
  const CleanOpsInput({
    required this.hint,
    this.iconAsset = '',
    this.prefixIconData,
    this.controller,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.fieldKey,
    this.isPassword = false,
    this.enabled = true,
    this.height = 54,
    this.maxLines = 1,
    this.errorText,
    this.maxLength,
    this.iconColor,
    super.key,
  });

  final String hint;
  final String iconAsset;
  final IconData? prefixIconData;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final bool isPassword;
  final bool enabled;
  final double height;
  final int maxLines;
  final String? errorText;
  final int? maxLength;
  final Color? iconColor;

  @override
  State<CleanOpsInput> createState() => _CleanOpsInputState();
}

class _CleanOpsInputState extends State<CleanOpsInput> {
  bool _obscureText = true;
  String? _validationError;

  OutlineInputBorder _outline(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    final effectiveError = widget.errorText ?? _validationError;
    final hasError = effectiveError != null && effectiveError.isNotEmpty;

    return AnimatedSize(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 6,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: TextFormField(
              key: widget.fieldKey,
              controller: widget.controller,
              enabled: widget.enabled,
              keyboardType: widget.keyboardType ?? TextInputType.text,
              textInputAction: widget.textInputAction,
              validator: (value) {
                final err = widget.errorText ?? widget.validator?.call(value);
                if (err != _validationError) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && err != _validationError) {
                      setState(() => _validationError = err);
                    }
                  });
                }
                return err;
              },
              errorBuilder: (_, _) => const SizedBox.shrink(),
              onChanged: widget.onChanged,
              onFieldSubmitted: widget.onFieldSubmitted,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              maxLines: widget.isPassword ? 1 : widget.maxLines,
              maxLength: widget.maxLength,
              textAlignVertical: widget.maxLines > 1
                  ? TextAlignVertical.top
                  : TextAlignVertical.center,
              obscureText: widget.isPassword && _obscureText,
              style: AppTextStyles.inputText,
              decoration: InputDecoration(
                filled: true,
                fillColor: widget.enabled
                    ? AppColors.surface
                    : const Color(0xFFF3F4F6),
                constraints: BoxConstraints(minHeight: widget.height),
                isDense: true,
                hintText: widget.hint,
                counterText: '',
                hintStyle: AppTextStyles.inputPlaceholder,
                prefixIcon: widget.maxLines > 1
                    ? Padding(
                        padding: const EdgeInsets.only(top: 15, bottom: 52),
                        child: widget.prefixIconData != null
                            ? Padding(
                                padding: const EdgeInsets.only(
                                  left: 17,
                                  right: 16,
                                ),
                                child: Icon(
                                  widget.prefixIconData,
                                  size: 20,
                                  color: widget.enabled
                                      ? (widget.iconColor ?? AppColors.muted)
                                      : AppColors.textSecondary.withValues(
                                          alpha: 0.35,
                                        ),
                                ),
                              )
                            : CleanOpsInputPrefixIcon(
                                iconAsset: widget.iconAsset,
                                enabled: widget.enabled,
                                iconColor: widget.iconColor,
                              ),
                      )
                    : (widget.prefixIconData != null
                          ? Padding(
                              padding: const EdgeInsets.only(
                                left: 17,
                                right: 16,
                              ),
                              child: Icon(
                                widget.prefixIconData,
                                size: 20,
                                color: widget.enabled
                                    ? (widget.iconColor ?? AppColors.muted)
                                    : AppColors.textSecondary.withValues(
                                        alpha: 0.35,
                                      ),
                              ),
                            )
                          : CleanOpsInputPrefixIcon(
                              iconAsset: widget.iconAsset,
                              enabled: widget.enabled,
                              iconColor: widget.iconColor,
                            )),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 53,
                  minHeight: 20,
                ),
                suffixIcon: widget.isPassword
                    ? CleanOpsPasswordToggle(
                        obscureText: _obscureText,
                        enabled: widget.enabled,
                        onToggle: () =>
                            setState(() => _obscureText = !_obscureText),
                      )
                    : null,
                border: _outline(AppColors.border, 1),
                enabledBorder: _outline(
                  hasError ? AppColors.error : AppColors.border,
                  hasError ? 1.5 : 1,
                ),
                disabledBorder: _outline(AppColors.border, 1),
                focusedBorder: _outline(
                  hasError ? AppColors.error : AppColors.orange,
                  2,
                ),
                errorBorder: _outline(AppColors.error, 1.5),
                focusedErrorBorder: _outline(AppColors.error, 1.5),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                // Suppress internal error text so the pill shadow never wraps it.
                errorStyle: const TextStyle(height: 0, fontSize: 0),
                errorMaxLines: 1,
              ),
            ),
          ),
          if (hasError)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Text(
                effectiveError,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.helperError,
              ),
            ),
        ],
      ),
    );
  }
}
