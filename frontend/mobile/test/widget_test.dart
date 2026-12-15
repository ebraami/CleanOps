import 'package:clean_ops/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CleanOps starts on the splash screen', (tester) async {
    await tester.pumpWidget(const CleanOpsApp());
    await tester.pump();

    expect(find.text('Checking your session…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}