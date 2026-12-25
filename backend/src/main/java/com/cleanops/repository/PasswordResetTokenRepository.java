package com.cleanops.repository;

import com.cleanops.model.PasswordResetToken;
import jakarta.persistence.LockModeType;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.stereotype.Repository;

@Repository
public interface PasswordResetTokenRepository extends JpaRepository<PasswordResetToken, UUID> {
    List<PasswordResetToken> findByUser_IdAndUsedAtIsNull(UUID userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<PasswordResetToken> findFirstByUser_IdAndUsedAtIsNullAndResetTokenHashIsNullOrderByCreatedAtDesc(
            UUID userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<PasswordResetToken> findFirstByResetTokenHashAndUsedAtIsNullAndExpiresAtAfter(
            String resetTokenHash, Instant now);
}
