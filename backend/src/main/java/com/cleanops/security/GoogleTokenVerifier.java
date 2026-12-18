package com.cleanops.security;

import com.cleanops.exception.ApiException;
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

    private final String clientId;
    private final JwtDecoder decoder =
            NimbusJwtDecoder.withJwkSetUri("https://www.googleapis.com/oauth2/v3/certs").build();

    public GoogleTokenVerifier(@Value("${google.client-id:}") String clientId) {
        this.clientId = clientId;
    }

    public GoogleUser verify(String idToken) {
        try {
            Jwt jwt = decoder.decode(idToken);
            String issuer = jwt.getClaimAsString("iss");
            boolean validIssuer = "accounts.google.com".equals(issuer)
                    || "https://accounts.google.com".equals(issuer);
            if (clientId.isBlank() || !validIssuer
                    || jwt.getAudience() == null || !jwt.getAudience().contains(clientId)
                    || !Boolean.TRUE.equals(jwt.getClaimAsBoolean("email_verified"))
                    || jwt.getClaimAsString("email") == null) {
                throw invalid();
            }
            return new GoogleUser(jwt.getSubject(), jwt.getClaimAsString("email"),
                    jwt.getClaimAsString("name"));
        } catch (JwtException e) {
            throw invalid();
        }
    }

    private static ApiException invalid() {
        return new ApiException("INVALID_GOOGLE_TOKEN", HttpStatus.UNAUTHORIZED,
                "Invalid Google token");
    }
}