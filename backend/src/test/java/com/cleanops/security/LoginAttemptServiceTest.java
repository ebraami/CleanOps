package com.cleanops.security;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class LoginAttemptServiceTest {

    @Test
    void blocksAfterFiveFailuresAndResetsOnSuccess() {
        LoginAttemptService service = new LoginAttemptService();
        String email = "citizen@example.com";

        for (int i = 0; i < 4; i++) {
            service.recordFailure(email);
            assertFalse(service.isBlocked(email));
        }

        service.recordFailure(email);
        assertTrue(service.isBlocked(email));

        service.reset(email);
        assertFalse(service.isBlocked(email));
    }
}
