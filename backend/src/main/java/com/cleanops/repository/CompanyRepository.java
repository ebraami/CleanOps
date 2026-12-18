package com.cleanops.repository;

import com.cleanops.model.Company;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.Optional;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
@Repository
public interface CompanyRepository extends JpaRepository<Company, UUID> {
    long countByActiveTrue();
    Optional<Company> findByInviteCode(String inviteCode);
    boolean existsByInviteCode(String inviteCode);
    Optional<Company> findByApplication_Id(UUID applicationId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Company c where c.inviteCode = :inviteCode")
    Optional<Company> findByInviteCodeForUpdate(@Param("inviteCode") String inviteCode);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Company c where c.id = :id")
    Optional<Company> findByIdForUpdate(@Param("id") UUID id);
}
