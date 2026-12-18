import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_content.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_swipe_pager.dart';
import 'package:flutter/material.dart';

class OnboardingViewBody extends StatefulWidget {
  const OnboardingViewBody({this.onComplete, super.key});
  final VoidCallback? onComplete;

  @override
  State<OnboardingViewBody> createState() => _OnboardingViewBodyState();
}

class _OnboardingViewBodyState extends State<OnboardingViewBody> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _isAnimating = false;
  bool _completionSent = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goBack() async {
    if (_isAnimating || _currentPage == 0 || !_pageController.hasClients) {
      return;
    }

    _isAnimating = true;
    try {
      await _pageController.previousPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } finally {
      _isAnimating = false;
    }
  }

  void _complete() {
    if (_completionSent) return;
    _completionSent = true;
    widget.onComplete?.call();
  }

  Future<void> _continue(int pageCount) async {
    if (_isAnimating || pageCount <= 0 || !_pageController.hasClients) return;

    if (_currentPage == pageCount - 1) {
      _complete();
      return;
    }

    _isAnimating = true;
    try {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    } finally {
      _isAnimating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final slides = getOnboardingSlides();
    return Scaffold(
      backgroundColor: AppColors.white,
      body: CustomOnboardingPageView(
        controller: _pageController,
        slides: slides,
        onPageChanged: (page) => setState(() => _currentPage = page),
        onBack: _goBack,
        onSkip: _complete,
        onContinue: () => _continue(slides.length),
      ),
    );
  }
}
