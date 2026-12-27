
package com.cleanops.exception;

import jakarta.persistence.EntityNotFoundException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.ConstraintViolationException;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.TreeMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.web.ErrorResponse;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

@RestControllerAdvice
public class GlobalExceptionHandler {
    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    @ExceptionHandler(ApiException.class)
    public ResponseEntity<ProblemDetail> handleApi(ApiException ex, HttpServletRequest request) {
        return response(ex.getStatus(), ex.getCode(), ex.getMessage(),
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ProblemDetail> handleValidation(
            MethodArgumentNotValidException ex, HttpServletRequest request) {
        Map<String, String> errors = new TreeMap<>();
        ex.getBindingResult().getFieldErrors()
                .forEach(e -> errors.putIfAbsent(e.getField(), e.getDefaultMessage()));
        return response(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Request validation failed",
                request.getRequestURI(), errors, HttpHeaders.EMPTY);
    }

    @ExceptionHandler(ConstraintViolationException.class)
    public ResponseEntity<ProblemDetail> handleConstraint(
            ConstraintViolationException ex, HttpServletRequest request) {
        Map<String, String> errors = new TreeMap<>();
        ex.getConstraintViolations()
                .forEach(e -> {
                    String prop = e.getPropertyPath().toString();
                    int dot = prop.lastIndexOf('.');
                    errors.putIfAbsent(dot >= 0 ? prop.substring(dot + 1) : prop, e.getMessage());
                });
        return response(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Request validation failed",
                request.getRequestURI(), errors, HttpHeaders.EMPTY);
    }

    @ExceptionHandler(MissingServletRequestParameterException.class)
    public ResponseEntity<ProblemDetail> handleMissingParam(
            MissingServletRequestParameterException ex, HttpServletRequest request) {
        Map<String, String> errors = Map.of(ex.getParameterName(), "Parameter is required");
        return response(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                "Missing required parameter '" + ex.getParameterName() + "'",
                request.getRequestURI(), errors, HttpHeaders.EMPTY);
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ProblemDetail> handleUnreadable(
            HttpMessageNotReadableException ex, HttpServletRequest request) {
        return response(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                "Malformed or missing JSON request body",
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ProblemDetail> handleMismatch(
            MethodArgumentTypeMismatchException ex, HttpServletRequest request) {
        return response(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                "Invalid value for parameter '" + ex.getName() + "'",
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler({EntityNotFoundException.class, NoSuchElementException.class})
    public ResponseEntity<ProblemDetail> handleNotFound(
            RuntimeException ex, HttpServletRequest request) {
        return response(HttpStatus.NOT_FOUND, "NOT_FOUND", "Requested resource was not found",
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler(AuthenticationException.class)
    public ResponseEntity<ProblemDetail> handleAuthentication(
            AuthenticationException ex, HttpServletRequest request) {
        return response(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "Authentication required",
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler(AccessDeniedException.class)
    public ResponseEntity<ProblemDetail> handleAccessDenied(
            AccessDeniedException ex, HttpServletRequest request) {
        return response(HttpStatus.FORBIDDEN, "FORBIDDEN", "Access denied",
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler(DataIntegrityViolationException.class)
    public ResponseEntity<ProblemDetail> handleIntegrity(
            DataIntegrityViolationException ex, HttpServletRequest request) {
        String cause = ex.getMostSpecificCause() == null
                ? "" : ex.getMostSpecificCause().getMessage();
        String lower = cause == null ? "" : cause.toLowerCase();
        boolean dupEmail = lower.contains("users_email_key")
                || lower.contains("uq_users_email")
                || (lower.contains("unique") && lower.contains("(email)"));
        String code = dupEmail ? "DUPLICATE_EMAIL" : "CONFLICT";
        return response(HttpStatus.CONFLICT, code,
                dupEmail ? "Email is already registered" : "Request conflicts with existing data",
                request.getRequestURI(), Map.of(), HttpHeaders.EMPTY);
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ProblemDetail> handleUnexpected(
            Exception ex, HttpServletRequest request) {
        if (ex instanceof ErrorResponse error) {
            int statusCode = error.getStatusCode().value();
            HttpStatus status = HttpStatus.resolve(statusCode);
            if (status == null) {
                status = HttpStatus.INTERNAL_SERVER_ERROR;
            }
            String detail = status.is5xxServerError()
                    ? "Unexpected server error" : error.getBody().getDetail();
            if (detail == null || detail.isBlank()) {
                detail = status.getReasonPhrase();
            }
            if (status.is5xxServerError()) {
                log.error("Unhandled server error", ex);
            }
            String code = status == HttpStatus.NOT_FOUND ? "NOT_FOUND"
                    : status == HttpStatus.UNAUTHORIZED ? "UNAUTHORIZED"
                    : status == HttpStatus.FORBIDDEN ? "FORBIDDEN"
                    : "HTTP_" + status.value();
            return response(status, code, detail, request.getRequestURI(),
                    Map.of(), error.getHeaders());
        }

        log.error("Unhandled server error", ex);
        return response(HttpStatus.INTERNAL_SERVER_ERROR, "INTERNAL_ERROR",
                "Unexpected server error", request.getRequestURI(),
                Map.of(), HttpHeaders.EMPTY);
    }

    private static ResponseEntity<ProblemDetail> response(
            HttpStatus status, String code, String detail,
            String path, Map<String, String> fieldErrors, HttpHeaders headers) {
        ProblemDetail body = ProblemDetailWriter.create(status, code, detail, path, fieldErrors);
        return ResponseEntity.status(status)
                .headers(headers)
                .contentType(MediaType.APPLICATION_PROBLEM_JSON)
                .body(body);
    }
}
