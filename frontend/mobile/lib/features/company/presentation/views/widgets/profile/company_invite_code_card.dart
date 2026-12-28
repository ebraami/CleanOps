import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class CompanyInviteCodeCard extends StatelessWidget {
  const CompanyInviteCodeCard({
    required this.inviteCode,
    required this.onCopy,
    required this.onRegenerate,
    this.isRegenerating = false,
    super.key,
  });

  final String inviteCode;
  final VoidCallback onCopy;
  final VoidCallback onRegenerate;
  final bool isRegenerating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.inputBorder),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.link_rounded, size: 17, color: AppColors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Share this code so staff can join your company',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2F8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: SelectableText(
              inviteCode,
              style: AppTextStyles.inputText.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.5,
                color: AppColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _InviteActionButton(
                  label: 'Copy Code',
                  icon: Icons.copy_rounded,
                  borderColor: AppColors.orange,
                  textColor: AppColors.orange,
                  onPressed: onCopy,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _InviteActionButton(
                  label: isRegenerating ? 'Regenerating…' : 'Regenerate',
                  icon: Icons.refresh_rounded,
                  borderColor: const Color(0xFFF0705A),
                  textColor: const Color(0xFFA63A27),
                  isLoading: isRegenerating,
                  onPressed: isRegenerating ? null : onRegenerate,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InviteActionButton extends StatelessWidget {
  const _InviteActionButton({
    required this.label,
    required this.icon,
    required this.borderColor,
    required this.textColor,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final IconData icon;
  final Color borderColor;
  final Color textColor;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: isLoading
            ? SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: textColor,
                ),
              )
            : Icon(icon, size: 17),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption.copyWith(
            color: textColor,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: textColor,
          backgroundColor: Colors.white,
          side: BorderSide(color: borderColor, width: 1.2),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
      ),
    );
  }
}
