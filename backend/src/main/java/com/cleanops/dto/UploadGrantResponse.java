package com.cleanops.dto;

public record UploadGrantResponse(
        String signedUploadUrl,
        String publicPhotoUrl,
        String objectPath,
        long expiresInSeconds) {}
