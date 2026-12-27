package com.cleanops.security;

import com.cleanops.exception.ApiException;
import java.util.Arrays;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.stereotype.Component;

@Component
public class GoogleTokenVerifier {

    public record GoogleUser(String sub, String email, String name) {
    }

    private final Set<String> clientIds;
    private final JwtDecoder decoder =
            NimbusJwtDecoder.withJwkSetUri("https://www.googleapis.com/oauth2/v3/certs").build();

    public GoogleTokenVerifier(@Value("${google.client-id:}") String clientIdConfig) {
        this.clientIds = Arrays.stream((clientIdConfig == null ? "" : clientIdConfig).split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .collect(Collectors.toUnmodifiableSet());
    }

    public GoogleUser verify(String idToken) {
        try {
            Jwt jwt = decoder.decode(idToken);
            String issuer = jwt.getClaimAsString("iss");
            boolean validIssuer = "accounts.google.com".equals(issuer)
                    || "https://accounts.google.com".equals(issuer);
            String sub = jwt.getSubject();
            String email = jwt.getClaimAsString("email");
            boolean validAudience = jwt.getAudience() != null
                    && jwt.getAudience().stream().anyMatch(clientIds::contains);
            if (clientIds.isEmpty() || !validIssuer || !validAudience
                    || sub == null || sub.isBlank()
                    || !Boolean.TRUE.equals(jwt.getClaimAsBoolean("email_verified"))
                    || email == null || email.isBlank()) {
                throw invalid();
            }
            return new GoogleUser(sub.trim(), email, jwt.getClaimAsString("name"));
        } catch (JwtException e) {
            throw invalid();
        }
    }

    private static ApiException invalid() {
        return new ApiException("INVALID_GOOGLE_TOKEN", HttpStatus.UNAUTHORIZED,
                "Invalid Google token");
    }
}