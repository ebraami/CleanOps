import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AuthFormField extends StatefulWidget {
  const AuthFormField({
    required this.hint,
    required this.iconAsset,
    this.controller,
    this.keyboardType,
    this.validator,
    this.onChanged,
    this.fieldKey,
    this.isPassword = false,
    this.height = 48,
    this.errorText,
    this.maxLength,
    super.key,
  });

  final String hint;
  final String iconAsset;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final bool isPassword;
  final double height;
  final String? errorText;
  final int? maxLength;

  @override
  State<AuthFormField> createState() => _AuthFormFieldState();
}

class _AuthFormFieldState extends State<AuthFormField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.height == 54 ? 18 : 16);
    final outline = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: AppColors.authFieldBorder),
    );
    final errorOutline = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: Color(0xFFE45151), width: 1.2),
    );

    return AnimatedSize(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A1A264D),
              blurRadius: 6,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: TextFormField(
          key: widget.fieldKey,
          controller: widget.controller,
          keyboardType: widget.keyboardType ?? TextInputType.text,
          validator: (value) =>
              widget.errorText ?? widget.validator?.call(value),
          onChanged: widget.onChanged,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          maxLines: 1,
          maxLength: widget.maxLength,
          textAlignVertical: TextAlignVertical.center,
          obscureText: widget.isPassword && _obscureText,
          style: TextStyle(color: AppColors.navy, fontSize: 14),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.white,
            constraints: BoxConstraints(minHeight: widget.height),
            isDense: true,
            hintText: widget.hint,
            counterText: '',
            hintStyle: TextStyle(color: AppColors.authMuted, fontSize: 14),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(15),
              child: SvgPicture.asset(
                'assets/images/figma/${widget.iconAsset}',
                width: 18,
                height: 18,
              ),
            ),
            suffixIcon: widget.isPassword
                ? IconButton(
                    onPressed: () =>
                        setState(() => _obscureText = !_obscureText),
                    icon: _obscureText
                        ? SvgPicture.asset(
                            'assets/images/figma/icon_eye_off.svg',
                            width: 19,
                            height: 19,
                          )
                        : const Icon(
                            Icons.visibility_outlined,
                            color: Color(0xFF465365),
                            size: 19,
                          ),
                  )
                : null,
            border: InputBorder.none,
            enabledBorder: outline,
            focusedBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: const BorderSide(color: AppColors.orange, width: 1.2),
            ),
            errorBorder: errorOutline,
            focusedErrorBorder: errorOutline,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            errorStyle: const TextStyle(
              color: Color(0xFFE45151),
              fontSize: 11,
              height: 1.2,
            ),
            errorMaxLines: 2,
          ),
        ),
      ),
    );
  }
}
