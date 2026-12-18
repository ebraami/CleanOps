package com.cleanops.repository;

import com.cleanops.model.CompanyApplication;
import com.cleanops.model.ApplicationStatus;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.Optional;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
@Repository
public interface ApplicationRepository extends JpaRepository<CompanyApplication, UUID> {
    long countByStatus(ApplicationStatus status);

    Optional<CompanyApplication> findFirstByApplicantUser_IdOrderBySubmittedAtDesc(UUID userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from CompanyApplication a where a.id = :id")
    Optional<CompanyApplication> findByIdForUpdate(@Param("id") UUID id);
}
