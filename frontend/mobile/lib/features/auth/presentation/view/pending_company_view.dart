import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/approval_progress_card.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_screen_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/pending_approval_illustration.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class PendingCompanyDisplayData {
  const PendingCompanyDisplayData({
    required this.companyName,
    required this.regionName,
    required this.submittedAt,
    this.status = 'PENDING',
    this.rejectionReason,
  });

  final String companyName;
  final String regionName;
  final String submittedAt;
  final String status;
  final String? rejectionReason;

  PendingCompanyDisplayData copyWith({
    String? companyName,
    String? regionName,
    String? submittedAt,
    String? status,
    String? rejectionReason,
  }) => PendingCompanyDisplayData(
    companyName: companyName ?? this.companyName,
    regionName: regionName ?? this.regionName,
    submittedAt: submittedAt ?? this.submittedAt,
    status: status ?? this.status,
    rejectionReason: rejectionReason ?? this.rejectionReason,
  );
}

class PendingCompanyView extends StatefulWidget {
  const PendingCompanyView({
    this.initialData = const PendingCompanyDisplayData(
      companyName: 'Your Waste Services Co.',
      regionName: 'Assigned Coverage Region',
      submittedAt: 'Submitted just now',
    ),
    this.fetchOnInit = false,
    this.onRefreshStatus,
    this.onWithdraw,
    this.onLogout,
    super.key,
  });

  final PendingCompanyDisplayData initialData;
  final bool fetchOnInit;
  final Future<PendingCompanyDisplayData?> Function()? onRefreshStatus;
  final Future<String?> Function()? onWithdraw;
  final Future<void> Function()? onLogout;

  @override
  State<PendingCompanyView> createState() => _PendingCompanyViewState();
}

class _PendingCompanyViewState extends State<PendingCompanyView> {
  late PendingCompanyDisplayData _data;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
    if (widget.fetchOnInit && widget.onRefreshStatus != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadInitialStatus();
        }
      });
    }
  }

  Future<void> _loadInitialStatus() async {
    if (widget.onRefreshStatus == null || _isRefreshing) return;

    setState(() => _isRefreshing = true);

    try {
      final next = await widget.onRefreshStatus!();
      if (!mounted || next == null) return;
      setState(() => _data = next);
    } catch (_) {
      // Preserve fallback data when silent startup sync fails.
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant PendingCompanyView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialData != widget.initialData) {
      _data = widget.initialData;
    }
  }

  bool get _isRejected => _data.status.toUpperCase() == 'REJECTED';
  bool get _isWithdrawn => _data.status.toUpperCase() == 'WITHDRAWN';
  bool get _isPending => _data.status.toUpperCase() == 'PENDING';

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;

    setState(() => _isRefreshing = true);

    try {
      if (widget.onRefreshStatus != null) {
        final next = await widget.onRefreshStatus!();

        if (!mounted) return;

        if (next != null) {
          setState(() => _data = next);
          return;
        }
      }

      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isRejected
                ? 'Your application was rejected.'
                : _isWithdrawn
                ? 'Your application was withdrawn.'
                : 'Application is still pending admin review.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not refresh status. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _handleWithdrawTap() async {
    if (_isRefreshing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: AppColors.modalOverlay,
      builder: (_) => _WithdrawApplicationModal(onWithdraw: widget.onWithdraw),
    );

    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Company application withdrawn.')),
      );

      context.go(AppRouter.kLoginView, extra: LoginNotice.withdrawn);
    }
  }

  Future<void> _handleLogout() async {
    if (widget.onLogout != null) {
      await widget.onLogout!();
    } else {
      if (!mounted) return;
      context.go(AppRouter.kLoginView);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    return AuthScreenShell(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: (width * .04).clamp(16, 32).toDouble()),
              const Center(child: PendingApprovalIllustration()),
              const SizedBox(height: 22),
              Text(
                _isRejected
                    ? 'Application Rejected'
                    : _isWithdrawn
                    ? 'Application Withdrawn'
                    : 'Application Pending\nApproval',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 22,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              _ApplicationSummaryCard(data: _data),
              if (_isPending) ...[
                const SizedBox(height: 16),
                const ApprovalProgressCard(),
                const SizedBox(height: 24),
                AuthPrimaryButton(
                  label: 'Refresh Status',
                  isLoading: _isRefreshing,
                  onPressed: _isRefreshing ? null : _handleRefresh,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: _isRefreshing ? null : _handleWithdrawTap,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.error,
                      side: const BorderSide(
                        color: AppColors.error,
                        width: 1.5,
                      ),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Withdraw Application'),
                  ),
                ),
              ] else
                const SizedBox(height: 24),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: _handleLogout,
                  child: const Text(
                    'Log Out',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApplicationSummaryCard extends StatelessWidget {
  const _ApplicationSummaryCard({required this.data});

  final PendingCompanyDisplayData data;

  @override
  Widget build(BuildContext context) {
    final statusUpper = data.status.toUpperCase();
    final isRejected = statusUpper == 'REJECTED';
    final isWithdrawn = statusUpper == 'WITHDRAWN';
    final badgeBg = isRejected
        ? AppColors.errorFill
        : (isWithdrawn ? const Color(0xFFE7EDF5) : AppColors.amberFill);
    final badgeFg = isRejected
        ? AppColors.errorTitle
        : (isWithdrawn ? AppColors.navy : AppColors.amberTitle);
    final badgeBorder = isRejected
        ? AppColors.error
        : (isWithdrawn ? AppColors.border : AppColors.amberStroke);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: AppColors.authShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data.companyName.isEmpty
                      ? 'Pending Company'
                      : data.companyName,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeBorder),
                ),
                child: Text(
                  data.status.toUpperCase(),
                  style: TextStyle(
                    color: badgeFg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Region: ${data.regionName.isEmpty ? '—' : data.regionName}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.submittedAt.trim().toLowerCase().startsWith('submitted')
                ? data.submittedAt.trim()
                : 'Submitted: ${data.submittedAt}',
            style: const TextStyle(color: AppColors.helperMuted, fontSize: 12),
          ),
          if (isRejected &&
              data.rejectionReason != null &&
              data.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.errorIconBg),
              ),
              child: Text(
                'Reason: ${data.rejectionReason!}',
                style: const TextStyle(
                  color: AppColors.errorTitle,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WithdrawApplicationModal extends StatefulWidget {
  const _WithdrawApplicationModal({this.onWithdraw});

  final Future<String?> Function()? onWithdraw;

  @override
  State<_WithdrawApplicationModal> createState() =>
      _WithdrawApplicationModalState();
}

class _WithdrawApplicationModalState extends State<_WithdrawApplicationModal> {
  bool _isLoading = false;
  String? _error;

  Future<void> _confirm() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final err = widget.onWithdraw == null
          ? 'Withdraw service is unavailable. Please try again.'
          : await widget.onWithdraw!();

      if (!mounted) return;

      if (err != null) {
        setState(() {
          _isLoading = false;
          _error = err;
        });
        return;
      }

      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = 'Could not withdraw application. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConfirmModal(
      title: 'Withdraw Application?',
      message:
          'Your pending company registration will be cancelled and this account will be deactivated.',
      confirmLabel: 'Withdraw',
      cancelLabel: 'Keep Application',
      loadingLabel: 'Withdrawing…',
      isLoading: _isLoading,
      errorMessage: _error,
      onConfirm: _isLoading ? null : _confirm,
    );
  }
}
