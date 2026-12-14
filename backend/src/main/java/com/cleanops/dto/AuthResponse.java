package com.cleanops.dto;

public record AuthResponse(String accessToken, String tokenType, long expiresInSeconds, UserProfile user) {
    public AuthResponse {
        if (!"Bearer".equals(tokenType)) {
            throw new IllegalArgumentException("tokenType must be Bearer");
        }
    }
}
