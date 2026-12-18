package com.cleanops.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record ReportResponse(
        UUID id,
        String status,
        String categoryName,
        BigDecimal severityScore,
        String severityLevel,
        String priority,
        String beforePhotoUrl,
        String description,
        LocationView location,
        Instant createdAt,
        Instant resolvedAt) {
    public record LocationView(
            UUID areaId,
            String areaName,
            double latitude,
            double longitude,
            String addressText) {}
}
