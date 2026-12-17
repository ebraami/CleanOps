
package com.cleanops.repository;

import com.cleanops.model.Report;
import jakarta.persistence.LockModeType;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.util.List;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

@Repository
public interface ReportRepository extends JpaRepository<Report, UUID> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from Report r where r.id = :id")
    Optional<Report> findByIdForUpdate(@Param("id") UUID id);

    @Query("select r from Report r join fetch r.location l join fetch l.area a "
            + "join fetch r.image where r.id = :id")
    Optional<Report> findDetailed(@Param("id") UUID id);

    @Query("select r from Report r join fetch r.location l join fetch l.area "
            + "join fetch r.image where r.id = :id and r.citizen.id = :owner")
    Optional<Report> findOwned(@Param("id") UUID id, @Param("owner") UUID owner);

    @Query("select r from Report r join fetch r.image where r.status = 'PENDING_AI' "
            + "order by r.createdAt asc")
    List<Report> findPendingAiWithImage(Pageable page);
}
