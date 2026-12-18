package com.cleanops.repository;

import com.cleanops.model.Proof;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.List;

@Repository
public interface ProofRepository extends JpaRepository<Proof, UUID> {
    List<Proof> findByAssignment_IdOrderBySubmittedAtDesc(UUID assignmentId);
    List<Proof> findByReport_IdOrderBySubmittedAtAsc(UUID reportId);
    boolean existsByAssignment_IdAndReviewStatus(UUID assignmentId, com.cleanops.model.ReviewStatus reviewStatus);
}
