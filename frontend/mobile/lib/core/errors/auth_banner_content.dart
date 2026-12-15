import 'package:clean_ops/core/errors/auth_notice_type.dart';

class AuthBannerContent {
  const AuthBannerContent({
    required this.title,
    required this.message,
    required this.type,
  });

  final String title;
  final String message;
  final AuthNoticeType type;
}
