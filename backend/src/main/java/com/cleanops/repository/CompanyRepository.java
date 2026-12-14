package com.cleanops.repository;

import com.cleanops.model.Company;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface CompanyRepository extends JpaRepository<Company, UUID> {

    Optional<Company> findByInviteCode(String inviteCode);

    Optional<Company> findByInviteCodeIgnoreCase(String inviteCode);

    boolean existsByNameIgnoreCase(String name);
}