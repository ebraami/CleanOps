package com.cleanops.security;

import com.cleanops.exception.ProblemDetailWriter;
import com.cleanops.security.AuthRateLimitService.Policy;
import com.cleanops.security.AuthRateLimitService.RateLimitDecision;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.net.InetAddress;
import java.nio.charset.StandardCharsets;
import org.springframework.http.HttpStatus;
import org.springframework.web.filter.OncePerRequestFilter;
import org.springframework.web.util.UriUtils;

/**
 * Servlet filter applying per-IP rate limits on public auth endpoints before controller dispatch.
 */
public class AuthRateLimitFilter extends OncePerRequestFilter {

    private final AuthRateLimitService rateLimiter;
    private final ObjectMapper objectMapper;

    public AuthRateLimitFilter(AuthRateLimitService rateLimiter, ObjectMapper objectMapper) {
        this.rateLimiter = rateLimiter;
        this.objectMapper = objectMapper;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain chain) throws ServletException, IOException {

        String canonicalPath = canonicalPath(request.getRequestURI());
        Policy policy = rateLimiter.resolvePolicy(request.getMethod(), canonicalPath);
        if (policy == null) {
            chain.doFilter(request, response);
            return;
        }

        String clientIp = extractClientIp(request);
        RateLimitDecision decision = rateLimiter.checkAndConsume(policy, clientIp);
        if (!decision.allowed()) {
            response.setHeader("Retry-After", String.valueOf(decision.retryAfterSeconds()));
            ProblemDetailWriter.write(
                    request,
                    response,
                    objectMapper,
                    HttpStatus.TOO_MANY_REQUESTS,
                    "RATE_LIMIT_EXCEEDED",
                    decision.detail());
            return;
        }

        chain.doFilter(request, response);
    }

    /** Percent-decodes and collapses duplicate slashes so encoded paths cannot bypass rate limits. */
    static String canonicalPath(String rawUri) {
        if (rawUri == null) {
            return "";
        }
        String decoded;
        try {
            decoded = UriUtils.decode(rawUri, StandardCharsets.UTF_8);
        } catch (IllegalArgumentException ex) {
            decoded = rawUri;
        }
        int semicolon = decoded.indexOf(';');
        if (semicolon >= 0) {
            decoded = decoded.substring(0, semicolon);
        }
        return decoded.replaceAll("/{2,}", "/");
    }

    /** Trusts X-Forwarded-For only from loopback/private reverse-proxy peers (e.g. Caddy on Docker bridge). */
    static String extractClientIp(HttpServletRequest request) {
        String remoteAddr = request.getRemoteAddr();
        String normalizedRemote = (remoteAddr == null || remoteAddr.isBlank()) ? "unknown" : remoteAddr.trim();
        if (isTrustedProxy(normalizedRemote)) {
            String forwardedFor = request.getHeader("X-Forwarded-For");
            if (forwardedFor != null && !forwardedFor.isBlank()) {
                // Walk right-to-left, skipping internal proxy hops (Docker/LB), picking the closest public client IP.
                String[] parts = forwardedFor.split(",");
                String fallback = null;
                for (int i = parts.length - 1; i >= 0; i--) {
                    String hop = parts[i].trim();
                    if (hop.isEmpty()) {
                        continue;
                    }
                    if (fallback == null) {
                        fallback = hop;
                    }
                    if (!isTrustedProxy(hop)) {
                        return hop;
                    }
                }
                if (fallback != null) {
                    return fallback;
                }
            }
        }
        return normalizedRemote;
    }

    private static boolean isTrustedProxy(String ip) {
        if ("unknown".equals(ip)) {
            return false;
        }
        try {
            InetAddress addr = InetAddress.getByName(ip);
            return addr.isLoopbackAddress() || addr.isSiteLocalAddress() || addr.isLinkLocalAddress();
        } catch (Exception ex) {
            return false;
        }
    }
}
