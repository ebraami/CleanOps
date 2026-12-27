package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.UserRepository;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/stats")
public class OperationsStatsController {
    private static final String PENDING_PROOF_REVIEW_COUNT_SQL = """
        select count(*) from assignments a
        join teams t on t.id = a.team_id
        join companies c on c.id = t.company_id
        where t.ops_manager_id = ? and t.active = TRUE and c.active = TRUE and a.status = 'PENDING_REVIEW'
        """;
    private static final String OPS_PAYLOAD_SQL = """
        WITH scope_areas AS (SELECT a.id area_id FROM teams t JOIN areas a ON a.team_id=t.id JOIN companies c ON c.id=t.company_id WHERE t.ops_manager_id=? AND t.active=TRUE AND a.active=TRUE AND c.active=TRUE),
        scope_teams AS (SELECT t.id team_id FROM teams t JOIN companies c ON c.id=t.company_id WHERE t.ops_manager_id=? AND t.active=TRUE AND c.active=TRUE),
        report_counts AS (SELECT count(*) FILTER (WHERE r.status IN ('SUBMITTED','ANALYZED','PENDING_AI','ASSIGNED','IN_PROGRESS','PENDING_REVIEW','REOPENED')) open_backlog_count,
          count(*) FILTER (WHERE r.status='PENDING_AI') pending_ai_count, count(*) FILTER (WHERE r.status='REOPENED') reopened_count,
          round(100.0*count(*) FILTER (WHERE r.status='REOPENED')/NULLIF(count(*),0),2) reopen_rate_pct
          FROM reports r JOIN locations l ON l.id=r.location_id WHERE l.area_id IN (SELECT area_id FROM scope_areas) AND r.status<>'CANCELLED'),
        dispatch AS (SELECT round(avg(EXTRACT(EPOCH FROM (assigned_at-created_at))/3600.0)::numeric,2) avg_dispatch_lag_hours FROM (
          SELECT DISTINCT ON(a.report_id) a.report_id,a.assigned_at,r.created_at FROM assignments a JOIN reports r ON r.id=a.report_id
          WHERE a.team_id IN (SELECT team_id FROM scope_teams) ORDER BY a.report_id,a.assigned_at,a.id) x WHERE assigned_at>=created_at),
        field_work AS (SELECT round(avg(EXTRACT(EPOCH FROM (completed_at-started_at))/3600.0)::numeric,2) avg_field_work_hours FROM (
          SELECT DISTINCT ON(a.report_id) a.report_id,a.started_at,a.completed_at FROM assignments a WHERE a.team_id IN (SELECT team_id FROM scope_teams)
          AND a.status='COMPLETED' AND a.started_at IS NOT NULL AND a.completed_at IS NOT NULL ORDER BY a.report_id,a.assigned_at DESC,a.id DESC) x WHERE completed_at>=started_at),
        proof_rates AS (SELECT round(100.0*count(*) FILTER(WHERE p.review_status='REJECTED')/NULLIF(count(*) FILTER(WHERE p.review_status IN('APPROVED','REJECTED')),0),2) rate
          FROM proofs p JOIN assignments a ON a.id=p.assignment_id WHERE a.team_id IN(SELECT team_id FROM scope_teams)),
        tickets_open AS (SELECT count(*) n FROM tickets tk JOIN reports r ON r.id=tk.report_id JOIN locations l ON l.id=r.location_id
          WHERE tk.ticket_type='REPORT_ISSUE' AND tk.status IN('OPEN','IN_REVIEW','ESCALATED') AND l.area_id IN(SELECT area_id FROM scope_areas)),
        sev AS (SELECT COALESCE(r.severity_level,'UNSPECIFIED') severity_level,count(*) report_count,round(100.0*count(*)/NULLIF(sum(count(*)) over(),0),2) share_pct
          FROM reports r JOIN locations l ON l.id=r.location_id WHERE l.area_id IN(SELECT area_id FROM scope_areas) AND r.status<>'CANCELLED' GROUP BY COALESCE(r.severity_level,'UNSPECIFIED')),
        pri AS (SELECT COALESCE(r.priority,'UNSPECIFIED') priority,count(*) report_count,round(100.0*count(*)/NULLIF(sum(count(*)) over(),0),2) share_pct
          FROM reports r JOIN locations l ON l.id=r.location_id WHERE l.area_id IN(SELECT area_id FROM scope_areas) AND r.status<>'CANCELLED' GROUP BY COALESCE(r.priority,'UNSPECIFIED'))
        SELECT jsonb_build_object('opsManagerId',?::uuid,'scopeAreas',COALESCE((SELECT jsonb_agg(jsonb_build_object('areaId',area_id)) FROM scope_areas),'[]'::jsonb),
          'openBacklogCount',rc.open_backlog_count,'pendingAiCount',rc.pending_ai_count,'reopenedCount',rc.reopened_count,'reopenRatePct',COALESCE(rc.reopen_rate_pct,0),
          'avgDispatchLagHours',COALESCE(d.avg_dispatch_lag_hours,0),'avgFieldWorkHours',COALESCE(f.avg_field_work_hours,0),
          'proofRejectionRatePct',COALESCE(pr.rate,0),'openReportIssueTickets',tk.n,
          'severityDistribution',COALESCE((SELECT jsonb_agg(jsonb_build_object('severityLevel',severity_level,'reportCount',report_count,'sharePct',share_pct) ORDER BY report_count DESC,severity_level ASC) FROM sev),'[]'::jsonb),
          'priorityDistribution',COALESCE((SELECT jsonb_agg(jsonb_build_object('priority',priority,'reportCount',report_count,'sharePct',share_pct) ORDER BY report_count DESC,priority ASC) FROM pri),'[]'::jsonb)) payload
        FROM report_counts rc,dispatch d,field_work f,proof_rates pr,tickets_open tk
        """;
    private final UserRepository users;
    private final JdbcTemplate jdbc;
    private final ObjectMapper mapper;
    public OperationsStatsController(UserRepository users, JdbcTemplate jdbc, ObjectMapper mapper) { this.users=users; this.jdbc=jdbc; this.mapper=mapper; }

    @GetMapping("/operations")
    public Map<String,Object> operations(Authentication auth) {
        UUID id;
        try { id=UUID.fromString(auth.getName()); } catch(RuntimeException e) { throw new ApiException("UNAUTHORIZED",HttpStatus.UNAUTHORIZED,"Invalid user identity"); }
        User user=users.findById(id).orElseThrow(()->new ApiException("NOT_FOUND",HttpStatus.NOT_FOUND,"User not found"));
        if(user.getRole()!=Role.OPERATIONS_MANAGER || user.getAccountStatus()!=AccountStatus.ACTIVE)
            throw new ApiException("FORBIDDEN",HttpStatus.FORBIDDEN,"Active Operations Manager role required");
        String payload=jdbc.queryForObject(OPS_PAYLOAD_SQL,String.class,id,id,id);
        try {
            Map<String,Object> result=mapper.readValue(payload,new TypeReference<>(){});
            Integer pending=jdbc.queryForObject(PENDING_PROOF_REVIEW_COUNT_SQL,Integer.class,id);
            result.put("pendingProofReviewsCount",pending==null?0:pending);
            return result;
        } catch(Exception e) { throw new ApiException("INTERNAL_ERROR",HttpStatus.INTERNAL_SERVER_ERROR,"Unable to build operations statistics"); }
    }
}
