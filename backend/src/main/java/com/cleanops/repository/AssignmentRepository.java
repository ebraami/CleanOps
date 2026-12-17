package com.cleanops.repository;

import com.cleanops.model.Assignment;
import com.cleanops.model.AssignmentStatus;
import java.util.UUID;
import java.util.Optional;
import java.util.List;
import java.util.Collection;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

@Repository
public interface AssignmentRepository extends JpaRepository<Assignment, UUID> {
    Optional<Assignment> findTopByReport_IdOrderByAssignedAtDesc(UUID reportId);

    List<Assignment> findByTeam_IdOrderByAssignedAtDesc(UUID teamId);
    List<Assignment> findByTeam_Company_IdOrderByAssignedAtDesc(UUID companyId);
    boolean existsByReport_IdAndStatusIn(UUID reportId, Collection<AssignmentStatus> statuses);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from Assignment a where a.id = :id")
    Optional<Assignment> findByIdForUpdate(@Param("id") UUID id);
}
