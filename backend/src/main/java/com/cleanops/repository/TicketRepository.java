package com.cleanops.repository;

import com.cleanops.model.Ticket;
import com.cleanops.model.TicketStatus;
import com.cleanops.model.TicketType;
import java.util.Collection;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

@Repository
public interface TicketRepository extends JpaRepository<Ticket, UUID> {
    long countByTicketTypeAndStatusIn(TicketType ticketType, Collection<TicketStatus> statuses);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select t from Ticket t where t.id = :id")
    java.util.Optional<Ticket> findByIdForUpdate(@Param("id") UUID id);
}
