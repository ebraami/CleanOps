package com.cleanops.repository;

import com.cleanops.model.CleaningTeam;
import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

@Repository
public interface CleaningTeamRepository extends JpaRepository<CleaningTeam, UUID> {
    long countByCompany_IdAndActiveTrue(UUID companyId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select t from CleaningTeam t where t.id = :id")
    Optional<CleaningTeam> findByIdForUpdate(@Param("id") UUID id);

    List<CleaningTeam> findByCompany_Id(UUID companyId);

    Optional<CleaningTeam> findByOperationsManager_Id(UUID operationsManagerId);
}
