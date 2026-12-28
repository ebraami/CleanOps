import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/core/errors/auth_notice_type.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:flutter/material.dart';

class LoginBannerSlot extends StatelessWidget {
  const LoginBannerSlot({this.stateBanner, this.initialNotice, super.key});

  final AuthBannerContent? stateBanner;
  final LoginNotice? initialNotice;

  AuthBannerContent? _fromNotice() => switch (initialNotice) {
    LoginNotice.pending => const AuthBannerContent(
      title: 'Awaiting Company Approval',
      message: 'Your company manager has not approved your request yet.',
      type: AuthNoticeType.warning,
    ),
    LoginNotice.withdrawn => const AuthBannerContent(
      title: 'Application Withdrawn',
      message: 'You withdrew your company application.',
      type: AuthNoticeType.warning,
    ),
    LoginNotice.rejected => const AuthBannerContent(
      title: 'Application Rejected',
      message: 'Your application was rejected. Contact support.',
      type: AuthNoticeType.error,
    ),
    LoginNotice.suspended => const AuthBannerContent(
      title: 'Account Suspended',
      message: 'This account is suspended. Contact CleanOps support for help.',
      type: AuthNoticeType.error,
    ),
    LoginNotice.restricted => const AuthBannerContent(
      title: 'Account Access Restricted',
      message: 'This account cannot access the application. Contact support.',
      type: AuthNoticeType.error,
    ),
    LoginNotice.sessionExpired => const AuthBannerContent(
      title: 'Session Expired',
      message: 'Please sign in again to continue.',
      type: AuthNoticeType.warning,
    ),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final activeBanner = stateBanner ?? _fromNotice();
    if (activeBanner == null) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(top: context.gap(18)),
      child: ErrorBanner.fromContent(activeBanner),
    );
  }
}
