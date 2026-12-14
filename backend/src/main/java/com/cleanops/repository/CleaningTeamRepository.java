package com.cleanops.repository;

import com.cleanops.model.CleaningTeam;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface CleaningTeamRepository extends JpaRepository<CleaningTeam, UUID> {
}
