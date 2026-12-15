package com.cleanops.repository;

import com.cleanops.model.CompanyApplication;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.Optional;
@Repository
public interface ApplicationRepository extends JpaRepository<CompanyApplication, UUID> {
    Optional<CompanyApplication> findFirstByApplicantUser_IdOrderBySubmittedAtDesc(UUID userId);
}
