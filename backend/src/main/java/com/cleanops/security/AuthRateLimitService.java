package com.cleanops.security;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.Objects;
import java.util.concurrent.ConcurrentHashMap;

/**
 * In-memory per-IP sliding-window rate limiter enforcing LLD Step 15 auth policies.
 */
public class AuthRateLimitService {

    public enum Policy {
        INVITE_VALIDATE(
                5, Duration.ofMinutes(1),
                20, Duration.ofHours(1),
                "Too many invite code validation requests from this IP. Please try again later."),
        AUTH_WRITE(
                10, Duration.ofMinutes(1),
                0, Duration.ZERO,
                "Too many authentication requests from this IP. Please try again later."),
        FORGOT_PASSWORD(
                5, Duration.ofMinutes(1),
                0, Duration.ZERO,
                "Too many password reset requests from this IP. Please try again later."),
        OTP_VERIFY(
                5, Duration.ofMinutes(1),
                0, Duration.ZERO,
                "Too many verification code attempts from this IP. Please try again later.");

        private final int maxPerMinute;
        private final Duration shortWindow;
        private final int maxPerHour;
        private final Duration longWindow;
        private final String detail;

        Policy(int maxPerMinute, Duration shortWindow, int maxPerHour, Duration longWindow, String detail) {
            this.maxPerMinute = maxPerMinute;
            this.shortWindow = shortWindow;
            this.maxPerHour = maxPerHour;
            this.longWindow = longWindow;
            this.detail = detail;
        }

        Duration retentionWindow() {
            return maxPerHour > 0 ? longWindow : shortWindow;
        }
    }

    public record RateLimitDecision(boolean allowed, long retryAfterSeconds, String detail) {
        static RateLimitDecision allow() {
            return new RateLimitDecision(true, 0L, "");
        }

        static RateLimitDecision deny(long retryAfterSeconds, String detail) {
            return new RateLimitDecision(false, Math.max(1L, retryAfterSeconds), detail);
        }
    }

    private static final int MAX_TRACKED_BUCKETS = 10_000;

    private final boolean enabled;
    private final Clock clock;
    private final Map<String, Bucket> buckets = new ConcurrentHashMap<>();

    public AuthRateLimitService(boolean enabled) {
        this(enabled, Clock.systemUTC());
    }

    public AuthRateLimitService(boolean enabled, Clock clock) {
        this.enabled = enabled;
        this.clock = Objects.requireNonNull(clock, "clock");
    }

    public boolean isEnabled() {
        return enabled;
    }

    /** Resolves which rate-limit policy applies to the incoming HTTP method + path, or null if exempt. */
    public Policy resolvePolicy(String method, String path) {
        if (method == null || path == null || !path.startsWith("/api/v1/auth/")) {
            return null;
        }
        String normalizedPath = path.length() > 1 && path.endsWith("/")
                ? path.substring(0, path.length() - 1)
                : path;

        if ("GET".equalsIgnoreCase(method) && "/api/v1/auth/invite-code/validate".equals(normalizedPath)) {
            return Policy.INVITE_VALIDATE;
        }
        if ("POST".equalsIgnoreCase(method) && (
                "/api/v1/auth/login".equals(normalizedPath)
                        || "/api/v1/auth/google".equals(normalizedPath)
                        || "/api/v1/auth/reset-password".equals(normalizedPath)
                        || normalizedPath.startsWith("/api/v1/auth/register/"))) {
            return Policy.AUTH_WRITE;
        }
        if ("POST".equalsIgnoreCase(method) && "/api/v1/auth/forgot-password".equals(normalizedPath)) {
            return Policy.FORGOT_PASSWORD;
        }
        if ("POST".equalsIgnoreCase(method)
                && "/api/v1/auth/reset-password/verify-code".equals(normalizedPath)) {
            return Policy.OTP_VERIFY;
        }
        return null;
    }

    /** Checks the rolling rate limits for the client IP and consumes one slot when allowed. */
    public RateLimitDecision checkAndConsume(Policy policy, String clientIp) {
        if (!enabled || policy == null) {
            return RateLimitDecision.allow();
        }
        String ipKey = (clientIp == null || clientIp.isBlank()) ? "unknown" : clientIp.trim();
        String bucketKey = policy.name() + ":" + ipKey;
        Instant now = clock.instant();

        if (buckets.size() > MAX_TRACKED_BUCKETS) {
            evictExpired(now);
        }

        Bucket bucket = buckets.computeIfAbsent(bucketKey, k -> new Bucket());
        return bucket.tryAcquire(policy, now);
    }

    public void reset() {
        buckets.clear();
    }

    private void evictExpired(Instant now) {
        buckets.entrySet().removeIf(entry -> {
            Policy policy = resolveBucketPolicy(entry.getKey());
            return entry.getValue().isIdleSince(now.minus(policy.retentionWindow()));
        });
    }

    private Policy resolveBucketPolicy(String bucketKey) {
        int colonIdx = bucketKey.indexOf(':');
        if (colonIdx > 0) {
            String prefix = bucketKey.substring(0, colonIdx);
            for (Policy p : Policy.values()) {
                if (p.name().equals(prefix)) {
                    return p;
                }
            }
        }
        return Policy.AUTH_WRITE;
    }

    private static final class Bucket {
        private final Deque<Instant> timestamps = new ArrayDeque<>();

        synchronized RateLimitDecision tryAcquire(Policy policy, Instant now) {
            Instant retentionCutoff = now.minus(policy.retentionWindow());
            while (!timestamps.isEmpty() && !timestamps.peekFirst().isAfter(retentionCutoff)) {
                timestamps.removeFirst();
            }

            Instant minuteCutoff = now.minus(policy.shortWindow);
            int minuteCount = 0;
            Instant oldestInMinute = null;
            for (Instant ts : timestamps) {
                if (ts.isAfter(minuteCutoff)) {
                    if (oldestInMinute == null) {
                        oldestInMinute = ts;
                    }
                    minuteCount++;
                }
            }
            if (minuteCount >= policy.maxPerMinute && oldestInMinute != null) {
                long waitSeconds = Duration.between(now, oldestInMinute.plus(policy.shortWindow)).getSeconds() + 1;
                return RateLimitDecision.deny(waitSeconds, policy.detail);
            }

            if (policy.maxPerHour > 0 && timestamps.size() >= policy.maxPerHour) {
                Instant oldestInHour = timestamps.peekFirst();
                long waitSeconds = oldestInHour == null
                        ? policy.longWindow.getSeconds()
                        : Duration.between(now, oldestInHour.plus(policy.longWindow)).getSeconds() + 1;
                return RateLimitDecision.deny(waitSeconds, policy.detail);
            }

            timestamps.addLast(now);
            return RateLimitDecision.allow();
        }

        synchronized boolean isIdleSince(Instant cutoff) {
            return timestamps.isEmpty() || !timestamps.peekLast().isAfter(cutoff);
        }
    }
}
