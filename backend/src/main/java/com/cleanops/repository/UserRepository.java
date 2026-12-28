package com.cleanops.repository;

import org.springframework.data.jpa.repository.EntityGraph;
import com.cleanops.model.User;
import jakarta.persistence.LockModeType;
import java.util.UUID;
import java.util.Collection;
import java.util.List;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.Role;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.util.Optional;
@Repository
public interface UserRepository extends JpaRepository<User, UUID> {
    long countByRoleAndAccountStatus(Role role, AccountStatus accountStatus);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from User u where u.id = :id")
    Optional<User> findByIdForUpdate(@Param("id") UUID id);

    @Override
    @EntityGraph(attributePaths = "company")
    Optional<User> findById(UUID id);

    @EntityGraph(attributePaths = {"company", "team"})
    Optional<User> findByEmail(String email);
    Optional<User> findByGoogleId(String googleId);
    boolean existsByEmail(String email);
    long countByCompany_IdAndRoleAndAccountStatusIn(UUID companyId, Role role,
            Collection<AccountStatus> accountStatuses);
    List<User> findByCompany_IdAndRoleIn(UUID companyId, Collection<Role> roles);
    List<User> findByTeam_OperationsManager_IdAndRole(UUID operationsManagerId, Role role);
    long countByTeam_IdAndRoleAndAccountStatus(UUID teamId, Role role, AccountStatus accountStatus);
}
