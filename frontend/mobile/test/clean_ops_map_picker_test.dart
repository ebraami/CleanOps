import 'dart:convert';
import 'dart:typed_data';

import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

class _TransparentTileProvider extends TileProvider {
  _TransparentTileProvider();

  static final Uint8List _pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_pixel);
  }
}

void main() {
  testWidgets('CleanOpsMapPicker pin mode returns selected coords and geocoded address', (
    tester,
  ) async {
    CleanOpsMapSelection? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await CleanOpsMapPicker.show(
                    context,
                    mode: CleanOpsMapMode.pin,
                    initialLatitude: 30.0567,
                    initialLongitude: 31.3308,
                    tileProvider: _TransparentTileProvider(),
                    reverseGeocode: (_, _) async => (
                      areaName: 'Nasr City',
                      address: 'Abbas El-Akkad St, Nasr City',
                    ),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Pick Location on Map'), findsOneWidget);
    expect(find.text('Abbas El-Akkad St, Nasr City'), findsOneWidget);
    expect(find.textContaining('30.05670, 31.33080'), findsOneWidget);

    await tester.tap(find.text('Confirm Pin'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.latitude, closeTo(30.0567, 0.0001));
    expect(result!.longitude, closeTo(31.3308, 0.0001));
    expect(result!.radiusKm, isNull);
    expect(result!.areaName, 'Nasr City');
    expect(result!.address, 'Abbas El-Akkad St, Nasr City');
  });

  testWidgets('CleanOpsMapPicker circle mode adjusts and returns coverage radiusKm', (
    tester,
  ) async {
    CleanOpsMapSelection? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await CleanOpsMapPicker.show(
                    context,
                    mode: CleanOpsMapMode.circle,
                    initialLatitude: 30.0444,
                    initialLongitude: 31.2357,
                    initialRadiusKm: 3.0,
                    tileProvider: _TransparentTileProvider(),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();

    expect(find.text('Select Coverage Area'), findsOneWidget);
    expect(find.text('3.0 km'), findsOneWidget);

    await tester.drag(find.byType(Slider), const Offset(100, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Confirm Coverage Area'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.radiusKm, isNotNull);
    expect(result!.radiusKm!, greaterThan(3.0));
  });
}
