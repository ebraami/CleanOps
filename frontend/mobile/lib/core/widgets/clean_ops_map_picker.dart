import 'dart:async';

import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

enum CleanOpsMapMode {
  /// Drop a single pin (Citizen New/Edit Report).
  pin,

  /// Drop a center pin and size a real-meter coverage circle (Company Area creation).
  circle,
}

class CleanOpsMapSelection {
  const CleanOpsMapSelection({
    required this.latitude,
    required this.longitude,
    this.radiusKm,
    this.areaName,
    this.address,
  });

  final double latitude;
  final double longitude;
  final double? radiusKm;
  final String? areaName;
  final String? address;
}

typedef ReverseGeocoder =
    Future<({String? areaName, String? address})> Function(
      double latitude,
      double longitude,
    );

typedef CurrentPositionFetcher =
    Future<({double latitude, double longitude, String? areaName, String? address})>
    Function();

typedef PlaceSearchResult = ({
  String label,
  double latitude,
  double longitude,
});

typedef PlaceSearcher = Future<List<PlaceSearchResult>> Function(String query);

/// Compact non-interactive OpenStreetMap preview for a locked coordinate.
class CleanOpsMapPreview extends StatelessWidget {
  const CleanOpsMapPreview({
    required this.latitude,
    required this.longitude,
    this.radiusKm,
    this.height = 128,
    this.onTap,
    this.tileProvider,
    super.key,
  });

  final double latitude;
  final double longitude;
  final double? radiusKm;
  final double height;
  final VoidCallback? onTap;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: radiusKm == null ? 15.5 : _zoomForRadius(radiusKm!),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.cleanops.clean_ops',
                    tileProvider: tileProvider,
                  ),
                  if (radiusKm != null && radiusKm! > 0)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: point,
                          radius: radiusKm! * 1000,
                          useRadiusInMeter: true,
                          color: AppColors.orange.withValues(alpha: 0.2),
                          borderColor: AppColors.orange,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: 40,
                        height: 40,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on,
                          color: AppColors.orange,
                          size: 38,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      margin: const EdgeInsets.all(10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.shadow,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.map_outlined,
                            size: 14,
                            color: AppColors.navy,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Adjust on map',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shared OpenStreetMap picker modal (`pin` for Citizen, `circle` for Area setup).
class CleanOpsMapPicker extends StatefulWidget {
  const CleanOpsMapPicker({
    this.mode = CleanOpsMapMode.pin,
    this.initialLatitude = 30.0444,
    this.initialLongitude = 31.2357,
    this.initialRadiusKm = 2.0,
    this.minRadiusKm = 0.5,
    this.maxRadiusKm = 15.0,
    this.reverseGeocode,
    this.fetchCurrentPosition,
    this.searchPlaces,
    this.tileProvider,
    this.title,
    super.key,
  });

  final CleanOpsMapMode mode;
  final double initialLatitude;
  final double initialLongitude;
  final double initialRadiusKm;
  final double minRadiusKm;
  final double maxRadiusKm;
  final ReverseGeocoder? reverseGeocode;
  final CurrentPositionFetcher? fetchCurrentPosition;
  final PlaceSearcher? searchPlaces;
  final TileProvider? tileProvider;
  final String? title;

  static Future<CleanOpsMapSelection?> show(
    BuildContext context, {
    CleanOpsMapMode mode = CleanOpsMapMode.pin,
    double initialLatitude = 30.0444,
    double initialLongitude = 31.2357,
    double initialRadiusKm = 2.0,
    double minRadiusKm = 0.5,
    double maxRadiusKm = 15.0,
    ReverseGeocoder? reverseGeocode,
    CurrentPositionFetcher? fetchCurrentPosition,
    PlaceSearcher? searchPlaces,
    TileProvider? tileProvider,
    String? title,
  }) => Navigator.of(context, rootNavigator: true).push<CleanOpsMapSelection>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CleanOpsMapPicker(
        mode: mode,
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
        initialRadiusKm: initialRadiusKm,
        minRadiusKm: minRadiusKm,
        maxRadiusKm: maxRadiusKm,
        reverseGeocode: reverseGeocode,
        fetchCurrentPosition: fetchCurrentPosition,
        searchPlaces: searchPlaces,
        tileProvider: tileProvider,
        title: title,
      ),
    ),
  );

  @override
  State<CleanOpsMapPicker> createState() => _CleanOpsMapPickerState();
}

class _CleanOpsMapPickerState extends State<CleanOpsMapPicker> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final Dio _searchDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
      headers: const {'User-Agent': 'CleanOps-Mobile/1.0'},
    ),
  );
  List<PlaceSearchResult> _searchResults = const [];
  bool _searching = false;
  String? _searchError;
  late LatLng _selected = LatLng(
    widget.initialLatitude,
    widget.initialLongitude,
  );
  late double _radiusKm = widget.initialRadiusKm.clamp(
    widget.minRadiusKm,
    widget.maxRadiusKm,
  );
  String? _areaName;
  String? _address;
  bool _geocoding = false;
  bool _locating = false;
  String? _gpsError;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scheduleReverseGeocode(_selected);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchDio.close(force: true);
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _runPlaceSearch() async {
    final query = _searchController.text.trim();
    if (query.length < 2 || _searching) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final results = widget.searchPlaces != null
          ? await widget.searchPlaces!(query)
          : await _searchNominatim(query);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searching = false;
        if (results.isEmpty) {
          _searchError = 'No places found for "$query".';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchResults = const [];
        _searching = false;
        _searchError = 'Could not search places right now. Try tapping the map.';
      });
    }
  }

  Future<List<PlaceSearchResult>> _searchNominatim(String query) async {
    final res = await _searchDio.get<List<dynamic>>(
      'https://nominatim.openstreetmap.org/search',
      queryParameters: {
        'q': query,
        'format': 'jsonv2',
        'limit': 5,
        'accept-language': 'en,ar',
      },
    );
    final data = res.data ?? const [];
    final out = <PlaceSearchResult>[];
    for (final item in data) {
      if (item is! Map) continue;
      final lat = double.tryParse('${item['lat']}');
      final lon = double.tryParse('${item['lon']}');
      final label = '${item['display_name'] ?? ''}'.trim();
      if (lat != null && lon != null && label.isNotEmpty) {
        out.add((label: label, latitude: lat, longitude: lon));
      }
    }
    return out;
  }

  void _selectSearchResult(PlaceSearchResult result) {
    final point = LatLng(result.latitude, result.longitude);
    setState(() {
      _selected = point;
      _areaName = result.label.split(',').first.trim();
      _address = result.label;
      _searchResults = const [];
      _searchError = null;
      _gpsError = null;
    });
    _mapController.move(
      point,
      widget.mode == CleanOpsMapMode.circle ? _zoomForRadius(_radiusKm) : 16.0,
    );
  }

  void _onPick(LatLng point) {
    setState(() {
      _selected = point;
      _areaName = null;
      _address = null;
      _gpsError = null;
    });
    _scheduleReverseGeocode(point);
  }

  void _scheduleReverseGeocode(LatLng point) {
    final geocoder = widget.reverseGeocode;
    if (geocoder == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      setState(() => _geocoding = true);
      try {
        final result = await geocoder(point.latitude, point.longitude);
        if (!mounted ||
            _selected.latitude != point.latitude ||
            _selected.longitude != point.longitude) {
          return;
        }
        setState(() {
          _areaName = result.areaName;
          _address = result.address;
          _geocoding = false;
        });
      } catch (_) {
        if (mounted) setState(() => _geocoding = false);
      }
    });
  }

  Future<void> _recenterOnGps() async {
    final fetcher = widget.fetchCurrentPosition;
    if (fetcher == null || _locating) return;
    _debounce?.cancel();
    setState(() {
      _locating = true;
      _gpsError = null;
    });
    try {
      final pos = await fetcher();
      if (!mounted) return;
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _selected = point;
        _areaName = pos.areaName;
        _address = pos.address;
        _locating = false;
      });
      if ((pos.areaName == null || pos.areaName!.isEmpty) &&
          (pos.address == null || pos.address!.isEmpty)) {
        _scheduleReverseGeocode(point);
      }
      _mapController.move(
        point,
        widget.mode == CleanOpsMapMode.circle
            ? _zoomForRadius(_radiusKm)
            : 16.0,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _gpsError = 'Could not get your current location. Try again or tap the map.';
      });
    }
  }

  void _confirm() {
    Navigator.of(context).pop(
      CleanOpsMapSelection(
        latitude: _selected.latitude,
        longitude: _selected.longitude,
        radiusKm: widget.mode == CleanOpsMapMode.circle ? _radiusKm : null,
        areaName: _areaName,
        address: _address,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCircle = widget.mode == CleanOpsMapMode.circle;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.navy,
        title: Text(
          widget.title ??
              (isCircle ? 'Select Coverage Area' : 'Pick Location on Map'),
          style: AppTextStyles.modalTitle,
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _runPlaceSearch(),
                  decoration: InputDecoration(
                    hintText: 'Search city, district, or street…',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searching
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.orange,
                              ),
                            ),
                          )
                        : IconButton(
                            tooltip: 'Search',
                            icon: const Icon(Icons.arrow_forward_rounded),
                            onPressed: _runPlaceSearch,
                          ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                if (_searchError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _searchError!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
                if (_searchResults.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final item = _searchResults[idx];
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.orangeText,
                            size: 20,
                          ),
                          title: Text(
                            item.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.navy,
                            ),
                          ),
                          onTap: () => _selectSearchResult(item),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _selected,
                    initialZoom: isCircle ? _zoomForRadius(_radiusKm) : 15.5,
                    onTap: (_, point) => _onPick(point),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.cleanops.clean_ops',
                      tileProvider: widget.tileProvider,
                    ),
                    if (isCircle)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _selected,
                            radius: _radiusKm * 1000,
                            useRadiusInMeter: true,
                            color: AppColors.orange.withValues(alpha: 0.2),
                            borderColor: AppColors.orange,
                            borderStrokeWidth: 2.5,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selected,
                          width: 48,
                          height: 48,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_on,
                            color: AppColors.orange,
                            size: 46,
                          ),
                        ),
                      ],
                    ),
                    const SimpleAttributionWidget(
                      source: Text('OpenStreetMap contributors'),
                    ),
                  ],
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.navy.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        child: Text(
                          isCircle
                              ? 'Tap anywhere to move center & adjust radius below'
                              : 'Tap anywhere on the map to move the pin',
                          style: AppTextStyles.caption.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.fetchCurrentPosition != null)
                  Positioned(
                    right: 14,
                    bottom: 28,
                    child: FloatingActionButton.small(
                      heroTag: 'cleanops_map_gps_btn',
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.navy,
                      onPressed: _locating ? null : _recenterOnGps,
                      child: _locating
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.orange,
                              ),
                            )
                          : const Icon(Icons.my_location),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        color: AppColors.orange,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _geocoding
                                  ? 'Looking up address…'
                                  : (_address?.isNotEmpty == true
                                        ? _address!
                                        : (_areaName?.isNotEmpty == true
                                              ? _areaName!
                                              : 'Pinned location')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.inputText.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                            Text(
                              '${_selected.latitude.toStringAsFixed(5)}, ${_selected.longitude.toStringAsFixed(5)}',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_gpsError != null) ...[
                    const SizedBox(height: 6),
                    Text(_gpsError!, style: AppTextStyles.helperError),
                  ],
                  if (isCircle) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          'Coverage radius',
                          style: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.navy,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${_radiusKm.toStringAsFixed(1)} km',
                          style: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.orange,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _radiusKm,
                      min: widget.minRadiusKm,
                      max: widget.maxRadiusKm,
                      activeColor: AppColors.orange,
                      onChanged: (value) {
                        setState(() => _radiusKm = value);
                        _mapController.move(_selected, _zoomForRadius(value));
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: AppColors.navyDeep,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _confirm,
                      child: Text(
                        isCircle ? 'Confirm Coverage Area' : 'Confirm Pin',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyDeep,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

double _zoomForRadius(double radiusKm) {
  if (radiusKm <= 1) return 14.2;
  if (radiusKm <= 2.5) return 13.0;
  if (radiusKm <= 5) return 12.0;
  if (radiusKm <= 10) return 11.0;
  return 10.2;
}
