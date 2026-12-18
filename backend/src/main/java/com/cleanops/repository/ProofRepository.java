
package com.cleanops.repository;

import com.cleanops.model.Proof;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface ProofRepository extends JpaRepository<Proof, UUID> {
    List<Proof> findByReport_IdOrderBySubmittedAtAsc(UUID reportId);
}
