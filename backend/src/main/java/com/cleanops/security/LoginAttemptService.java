package com.cleanops.security;

import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Service;

@Service
public class LoginAttemptService {

    private static final int MAX_FAILURES = 5;
    private static final Duration WINDOW = Duration.ofMinutes(15);

    private record Attempts(int count, Instant windowStart) {
        boolean expired() {
            return Instant.now().isAfter(windowStart.plus(WINDOW));
        }
    }

    private final Map<String, Attempts> attempts = new ConcurrentHashMap<>();

    public boolean isBlocked(String email) {
        Attempts a = attempts.get(email);
        return a != null && !a.expired() && a.count() >= MAX_FAILURES;
    }

    public void recordFailure(String email) {
        attempts.compute(email, (key, a) -> a == null || a.expired()
                ? new Attempts(1, Instant.now())
                : new Attempts(a.count() + 1, a.windowStart()));
    }

    public void reset(String email) {
        attempts.remove(email);
    }
}