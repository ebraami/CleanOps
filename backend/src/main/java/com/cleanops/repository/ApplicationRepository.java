package com.cleanops.repository;

import com.cleanops.model.Application;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface ApplicationRepository extends JpaRepository<Application, UUID> {

    List<Application> findByApplicantUser_IdOrderBySubmittedAtDesc(UUID applicantUserId);

    Optional<Application> findByIdAndApplicantUser_Id(UUID id, UUID applicantUserId);

    boolean existsByApplicantUser_IdAndStatus(UUID applicantUserId, String status);
}