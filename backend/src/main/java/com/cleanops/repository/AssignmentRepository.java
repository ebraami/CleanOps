package com.cleanops.repository;

import com.cleanops.model.Assignment;
import java.util.UUID;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface AssignmentRepository extends JpaRepository<Assignment, UUID> {
    Optional<Assignment> findTopByReport_IdOrderByAssignedAtDesc(UUID reportId);
}
