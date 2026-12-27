package com.cleanops.controller;

import com.cleanops.service.PasswordResetService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class PasswordResetController {
    private static final String GENERIC_MESSAGE =
            "If an eligible account exists for this email, a verification code has been sent.";
    private final PasswordResetService service;

    public PasswordResetController(PasswordResetService service) {
        this.service = service;
    }

    @PostMapping("/forgot-password")
    public ResponseEntity<ForgotPasswordResponse> forgotPassword(
            @Valid @RequestBody ForgotPasswordRequest body) {
        service.requestReset(body.email());
        return ResponseEntity.ok(new ForgotPasswordResponse(true, GENERIC_MESSAGE));
    }

    @PostMapping("/reset-password/verify-code")
    public VerifyCodeResponse verifyCode(@Valid @RequestBody VerifyCodeRequest body) {
        return new VerifyCodeResponse(service.verifyCode(body.email(), body.code()));
    }

    @PostMapping("/reset-password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void resetPassword(@Valid @RequestBody ResetPasswordRequest body) {
        service.resetPassword(body.resetToken(), body.newPassword());
    }

    public record ForgotPasswordRequest(@NotBlank @Email @Size(max = 255) String email) {
        public ForgotPasswordRequest {
            email = email == null ? null : email.trim();
        }
    }
    public record ForgotPasswordResponse(boolean sent, String message) {}
    public record VerifyCodeRequest(@NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Pattern(regexp = "\\d{6}") String code) {
        public VerifyCodeRequest {
            email = email == null ? null : email.trim();
            code = code == null ? null : code.trim();
        }
    }
    public record VerifyCodeResponse(String resetToken) {}
    public record ResetPasswordRequest(@NotBlank @Size(max = 128) String resetToken,
            @NotBlank @Size(min = 8, max = 72) String newPassword) {
        public ResetPasswordRequest {
            resetToken = resetToken == null ? null : resetToken.trim();
        }
    }
}
