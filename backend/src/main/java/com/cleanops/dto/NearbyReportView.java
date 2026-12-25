package com.cleanops.dto;

import java.time.Instant;
import java.util.UUID;

public record NearbyReportView(UUID id, String status, String category, String severityLevel,
                               double distanceMeters, double latitude, double longitude,
                               String addressText, Instant createdAt) {}