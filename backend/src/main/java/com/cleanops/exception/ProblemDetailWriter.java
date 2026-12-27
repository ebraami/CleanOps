package com.cleanops.exception;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.net.URI;
import java.time.Instant;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;

public final class ProblemDetailWriter {
    private ProblemDetailWriter() {}

    public static void write(HttpServletRequest request, HttpServletResponse response,
                             ObjectMapper mapper, HttpStatus status, String code, String detail)
            throws IOException {
        ProblemDetail problem = create(status, code, detail, request.getRequestURI(), Map.of());
        response.setStatus(status.value());
        response.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
        mapper.writeValue(response.getOutputStream(), problem);
    }

    public static ProblemDetail create(HttpStatus status, String code, String detail,
                                       String path, Map<String, String> fieldErrors) {
        String slug = code.toLowerCase().replace('_', '-');
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(status, detail);
        problem.setType(URI.create("https://api.cleanops.example.com/problems/" + slug));
        if (path != null && !path.isBlank()) {
            try {
                problem.setInstance(URI.create(path.replace(" ", "%20")));
            } catch (IllegalArgumentException ex) {
                problem.setInstance(URI.create("/invalid-path"));
            }
        }
        problem.setProperty("code", code);
        problem.setProperty("timestamp", Instant.now());
        if (fieldErrors != null && !fieldErrors.isEmpty()) {
            problem.setProperty("fieldErrors", fieldErrors);
        }
        return problem;
    }
}
