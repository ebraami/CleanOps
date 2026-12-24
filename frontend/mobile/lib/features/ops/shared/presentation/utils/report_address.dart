import 'package:clean_ops/shared/domain/models/shared_models.dart';

String reportAddress(SharedReport report) =>
    report.location.addressText?.trim().isNotEmpty == true
    ? report.location.addressText!
    : report.location.areaName;
