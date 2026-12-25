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
import org.springframework.http.HttpStatus;
import org.springframework.web.filter.OncePerRequestFilter;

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

        Policy policy = rateLimiter.resolvePolicy(request.getMethod(), request.getRequestURI());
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

    /** Uses the first hop of X-Forwarded-For behind Caddy reverse proxy, falling back to remoteAddr. */
    static String extractClientIp(HttpServletRequest request) {
        String forwardedFor = request.getHeader("X-Forwarded-For");
        if (forwardedFor != null && !forwardedFor.isBlank()) {
            int comma = forwardedFor.indexOf(',');
            String firstHop = (comma >= 0 ? forwardedFor.substring(0, comma) : forwardedFor).trim();
            if (!firstHop.isEmpty()) {
                return firstHop;
            }
        }
        String remoteAddr = request.getRemoteAddr();
        return (remoteAddr == null || remoteAddr.isBlank()) ? "unknown" : remoteAddr.trim();
    }
}
