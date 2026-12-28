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
    List<Assignment> findByReport_IdAndStatus(UUID reportId, AssignmentStatus status);

    @Query("select a from Assignment a join fetch a.team t left join fetch t.company where a.id = :assignmentId and a.status <> :cancelled and t.id = (select u.team.id from User u where u.id = :memberId)")
    Optional<Assignment> findActiveAssignmentForMember(@Param("assignmentId") UUID assignmentId,
            @Param("memberId") UUID memberId, @Param("cancelled") AssignmentStatus cancelled);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from Assignment a where a.id = :id")
    Optional<Assignment> findByIdForUpdate(@Param("id") UUID id);
}
