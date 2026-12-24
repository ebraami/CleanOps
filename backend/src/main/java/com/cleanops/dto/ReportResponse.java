package com.cleanops.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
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
        List<ProofResponse> proofs,
        Instant createdAt,
        Instant resolvedAt) {
    public record LocationView(
            UUID areaId,
            String areaName,
            double latitude,
            double longitude,
            String addressText,
            String zoneCode) {}

    public record ProofResponse(
            UUID id,
            String photoUrl,
            String completionNotes,
            String reviewStatus,
            Instant reviewedAt) {}
}
