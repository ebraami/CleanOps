package com.cleanops.repository;

import com.cleanops.model.Area;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

@Repository
public interface AreaRepository extends JpaRepository<Area, UUID> {
    @Query("select a from Area a join fetch a.team t join fetch a.company c "
            + "where a.active = true and t.active = true and c.active = true")
    List<Area> findActiveRoutingAreas();

    List<Area> findByCompany_Id(UUID companyId);

    Optional<Area> findByTeam_Id(UUID teamId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from Area a where a.id = :id")
    Optional<Area> findByIdForUpdate(@Param("id") UUID id);
}