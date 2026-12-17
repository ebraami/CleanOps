package com.cleanops.repository;

import com.cleanops.model.Area;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.List;
import org.springframework.data.jpa.repository.Query;

@Repository
public interface AreaRepository extends JpaRepository<Area, UUID> {
    @Query("select a from Area a join fetch a.team t join fetch a.company c "
            + "where a.active = true and t.active = true and c.active = true")
    List<Area> findActiveRoutingAreas();
}
