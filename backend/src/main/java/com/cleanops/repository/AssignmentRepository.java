package com.cleanops.repository;

import com.cleanops.model.Assignment;
import com.cleanops.model.AssignmentStatus;
import java.util.UUID;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

@Repository
public interface AssignmentRepository extends JpaRepository<Assignment, UUID> {
    Optional<Assignment> findTopByReport_IdOrderByAssignedAtDesc(UUID reportId);
<<<<<<< HEAD
=======

    @Query("select a from Assignment a where a.id = :assignmentId "
            + "and a.status <> :cancelled and a.team.id = "
            + "(select u.team.id from User u where u.id = :memberId)")
    Optional<Assignment> findActiveAssignmentForMember(@Param("assignmentId") UUID assignmentId,
            @Param("memberId") UUID memberId, @Param("cancelled") AssignmentStatus cancelled);
>>>>>>> origin
}
