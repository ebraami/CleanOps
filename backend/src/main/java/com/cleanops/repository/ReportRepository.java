package com.cleanops.repository;

import com.cleanops.model.Report;
import com.cleanops.model.ReportStatus;
import java.util.Collection;
import java.util.UUID;
import java.util.List;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

@Repository
public interface ReportRepository extends JpaRepository<Report, UUID> {
    long countByStatus(ReportStatus status);
    long countByStatusIn(Collection<ReportStatus> statuses);

    @Query("select r from Report r join fetch r.location left join fetch r.category where r.status in :statuses")
    List<Report> findByStatusInWithLocation(@Param("statuses") Collection<ReportStatus> statuses);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from Report r where r.id = :id")
    java.util.Optional<Report> findByIdForUpdate(@Param("id") UUID id);

    @Query("select r from Report r join fetch r.location l join fetch l.area a join fetch r.image where r.id = :id")
    java.util.Optional<Report> findDetailed(@Param("id") UUID id);

    @Query("select r from Report r join fetch r.location l join fetch l.area join fetch r.image where r.id = :id and r.citizen.id = :owner")
    java.util.Optional<Report> findOwned(@Param("id") UUID id, @Param("owner") UUID owner);

    @Query("select r from Report r join fetch r.image where r.status = com.cleanops.model.ReportStatus.PENDING_AI order by r.createdAt asc")
    List<Report> findPendingAiWithImage(Pageable page);
}
