package com.cleanops.security;

import static org.junit.jupiter.api.Assertions.*;

import com.cleanops.security.AuthRateLimitService.Policy;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;

class AuthRateLimitServiceTest {

    private static final class MutableClock extends Clock {
        private Instant current;

        MutableClock(Instant start) {
            this.current = start;
        }

        void advance(Duration duration) {
            current = current.plus(duration);
        }

        @Override
        public ZoneOffset getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(java.time.ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return current;
        }
    }

    @Test
    void enforcesInviteCodePerMinuteAndPerHourLimits() {
        var clock = new MutableClock(Instant.parse("2026-12-24T12:00:00Z"));
        var service = new AuthRateLimitService(true, clock);

        // 4 bursts of 5 requests/min spaced 2 minutes apart = 20 allowed in the hour.
        for (int burst = 0; burst < 4; burst++) {
            for (int i = 0; i < 5; i++) {
                assertTrue(service.checkAndConsume(Policy.INVITE_VALIDATE, "198.51.100.1").allowed());
            }
            var sixthInMinute = service.checkAndConsume(Policy.INVITE_VALIDATE, "198.51.100.1");
            assertFalse(sixthInMinute.allowed());
            assertTrue(sixthInMinute.retryAfterSeconds() >= 1);
            clock.advance(Duration.ofMinutes(2));
        }

        // 21st request inside the same hour must be blocked by the 20/hr cap.
        var hourlyBlocked = service.checkAndConsume(Policy.INVITE_VALIDATE, "198.51.100.1");
        assertFalse(hourlyBlocked.allowed());
        assertTrue(hourlyBlocked.retryAfterSeconds() > 60);

        // Different IP remains unaffected.
        assertTrue(service.checkAndConsume(Policy.INVITE_VALIDATE, "198.51.100.2").allowed());

        // Advancing past 1 hour clears the hourly window.
        clock.advance(Duration.ofMinutes(55));
        assertTrue(service.checkAndConsume(Policy.INVITE_VALIDATE, "198.51.100.1").allowed());
    }

    @Test
    void enforcesTenPerMinuteOnAuthWriteEndpointsAndResetsAfterMinute() {
        var clock = new MutableClock(Instant.parse("2026-12-24T12:00:00Z"));
        var service = new AuthRateLimitService(true, clock);

        assertEquals(Policy.INVITE_VALIDATE, service.resolvePolicy("GET", "/api/v1/auth/invite-code/validate"));
        assertEquals(Policy.AUTH_WRITE, service.resolvePolicy("POST", "/api/v1/auth/login"));
        assertEquals(Policy.AUTH_WRITE, service.resolvePolicy("POST", "/api/v1/auth/google"));
        assertEquals(Policy.AUTH_WRITE, service.resolvePolicy("POST", "/api/v1/auth/reset-password"));
        assertEquals(Policy.AUTH_WRITE, service.resolvePolicy("POST", "/api/v1/auth/register/citizen"));
        assertEquals(Policy.AUTH_WRITE, service.resolvePolicy("POST", "/api/v1/auth/register/staff"));
        assertEquals(Policy.AUTH_WRITE, service.resolvePolicy("POST", "/api/v1/auth/register/company-application"));
        assertEquals(Policy.FORGOT_PASSWORD, service.resolvePolicy("POST", "/api/v1/auth/forgot-password"));
        assertEquals(Policy.OTP_VERIFY, service.resolvePolicy("POST", "/api/v1/auth/reset-password/verify-code"));
        assertNull(service.resolvePolicy("OPTIONS", "/api/v1/auth/login"));
        assertNull(service.resolvePolicy("GET", "/health"));

        for (int i = 0; i < 5; i++) {
            assertTrue(service.checkAndConsume(Policy.OTP_VERIFY, "203.0.113.6").allowed());
        }
        assertFalse(service.checkAndConsume(Policy.OTP_VERIFY, "203.0.113.6").allowed());

        for (int i = 0; i < 10; i++) {
            assertTrue(service.checkAndConsume(Policy.AUTH_WRITE, "203.0.113.5").allowed());
        }
        assertFalse(service.checkAndConsume(Policy.AUTH_WRITE, "203.0.113.5").allowed());

        clock.advance(Duration.ofSeconds(61));
        assertTrue(service.checkAndConsume(Policy.AUTH_WRITE, "203.0.113.5").allowed());
    }

    @Test
    void allowsAllWhenDisabled() {
        var service = new AuthRateLimitService(false);
        for (int i = 0; i < 25; i++) {
            assertTrue(service.checkAndConsume(Policy.INVITE_VALIDATE, "127.0.0.1").allowed());
        }
    }
}
