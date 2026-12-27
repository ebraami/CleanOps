package com.cleanops.security;

import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Service;

@Service
public class LoginAttemptService {

    private static final int MAX_FAILURES = 5;
    private static final int MAX_TRACKED_EMAILS = 5_000;
    private static final Duration WINDOW = Duration.ofMinutes(15);

    private record Attempts(int count, Instant windowStart) {
        boolean expired() {
            return Instant.now().isAfter(windowStart.plus(WINDOW));
        }

        long retryAfterSeconds() {
            long secs = Duration.between(Instant.now(), windowStart.plus(WINDOW)).getSeconds();
            return Math.max(1L, secs);
        }
    }

    private final Map<String, Attempts> attempts = new ConcurrentHashMap<>();

    public boolean isBlocked(String email) {
        Attempts a = attempts.get(email);
        if (a == null) {
            return false;
        }
        if (a.expired()) {
            attempts.remove(email, a);
            return false;
        }
        return a.count() >= MAX_FAILURES;
    }

    public long retryAfterSeconds(String email) {
        Attempts a = attempts.get(email);
        return (a == null || a.expired()) ? 1L : a.retryAfterSeconds();
    }

    public void recordFailure(String email) {
        if (attempts.size() > MAX_TRACKED_EMAILS) {
            attempts.entrySet().removeIf(e -> e.getValue().expired());
        }
        if (attempts.size() >= MAX_TRACKED_EMAILS && !attempts.containsKey(email)) {
            return;
        }
        attempts.compute(email, (key, a) -> a == null || a.expired()
                ? new Attempts(1, Instant.now())
                : new Attempts(a.count() + 1, a.windowStart()));
    }

    public void reset(String email) {
        attempts.remove(email);
    }
}