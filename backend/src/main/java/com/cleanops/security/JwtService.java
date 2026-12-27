
package com.cleanops.security;

import com.cleanops.dto.AuthResponse;
import com.cleanops.dto.UserProfile;
import com.cleanops.model.User;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.io.Decoders;
import io.jsonwebtoken.security.Keys;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;
import java.util.UUID;
import javax.crypto.SecretKey;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class JwtService {
    public static final String ISSUER = "cleanops-api";
    private final SecretKey key;
    private final Duration lifetime;

    public JwtService(@Value("${jwt.secret:}") String base64Secret,
                      @Value("${jwt.expiration-minutes:60}") long expirationMinutes) {
        if (base64Secret == null || base64Secret.isBlank()) {
            throw new IllegalStateException("JWT_SECRET must be configured as a Base64 secret");
        }
        if (expirationMinutes <= 0) {
            throw new IllegalArgumentException("JWT expiration must be positive");
        }
        this.key = Keys.hmacShaKeyFor(Decoders.BASE64.decode(base64Secret.trim()));
        this.lifetime = Duration.ofMinutes(expirationMinutes);
    }

    public String generateToken(User user) {
        return generateToken(
                user.getId(),
                user.getRole().name(),
                user.getAccountStatus().name(),
                user.getCompany() == null ? null : user.getCompany().getId(),
                user.getTeam() == null ? null : user.getTeam().getId()
        );
    }

    public String generateToken(UUID userId, String role, String accountStatus,
                                UUID companyId, UUID teamId) {
        Instant now = Instant.now();

        var builder = Jwts.builder()
                .issuer(ISSUER)
                .subject(userId.toString())
                .claim("role", role)
                .claim("accountStatus", accountStatus)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plus(lifetime)));

        if (companyId != null) {
            builder.claim("companyId", companyId.toString());
        }
        if (teamId != null) {
            builder.claim("teamId", teamId.toString());
        }

        return builder.signWith(key, Jwts.SIG.HS256).compact();
    }

    public long expiresInSeconds() {
        return lifetime.toSeconds();
    }

    public AuthResponse createAuthResponse(User user) {
        return new AuthResponse(
                generateToken(user),
                "Bearer",
                lifetime.toSeconds(),
                UserProfile.from(user)
        );
    }

    public Claims parse(String token) {
        return Jwts.parser()
                .verifyWith(key)
                .requireIssuer(ISSUER)
                .clockSkewSeconds(30)
                .build()
                .parseSignedClaims(token)
                .getPayload();
    }
}
