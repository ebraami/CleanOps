package com.cleanops.dto;
import jakarta.validation.constraints.*; import java.util.UUID;
public record UploadGrantRequest(@NotBlank @Pattern(regexp="REPORT_BEFORE|ASSIGNMENT_AFTER") String purpose, UUID assignmentId, @NotBlank @Pattern(regexp="image/(jpeg|png|webp)") String contentType) {}
