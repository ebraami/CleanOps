package com.cleanops.security;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Instant;

public final class ProblemWriter {

    private ProblemWriter() {
    }

    public static void unauthorized(HttpServletRequest request, HttpServletResponse response,
                                    String detail) throws IOException {
        response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
        response.setContentType("application/problem+json");
        response.getWriter().write(String.format(
                "{\"type\":\"about:blank\",\"title\":\"Unauthorized\",\"status\":401,"
                        + "\"detail\":\"%s\",\"instance\":\"%s\",\"code\":\"UNAUTHORIZED\","
                        + "\"timestamp\":\"%s\"}",
                detail, request.getRequestURI(), Instant.now()));
    }
}