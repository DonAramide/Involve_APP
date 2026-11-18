import { hmoPortalService } from '../src/modules/health-insurance/services/hmo-portal.service';
import { ResolvedInstitutionContext } from '../src/modules/health-insurance/services/institution-classification.service';
import { supabaseAdmin } from '../src/db/supabase';

jest.mock('../src/db/supabase', () => ({
  supabaseAdmin: {
    from: jest.fn(),
  },
  supabase: {
    from: jest.fn(),
  },
}));

const baseCtx = {
  agentId: 'agent-1',
  authUserId: 'user-hmo-1',
  email: 'hmo@leadway.test',
  institutionId: 'inst-hmo-1',
  institutionCode: 'LEADWAY',
  institutionName: 'LeadwayTest Agent HMO',
  institutionType: 'HMO',
  portalMode: 'HMO',
  approvalStatus: 'ACTIVE',
  kycStatus: 'VERIFIED',
  isVerified: true,
  featureEnabled: true,
  hmoProviderId: 'prov-leadway-1',
  hmoProviderCode: 'LEADWAY',
  hmoRole: 'HMO_ADMIN',
  hmoPermissions: ['hmo.dashboard.view', 'hmo.members.view', 'hmo.claims.view', 'hmo.preauth.view'],
  restrictionReason: null,
} as ResolvedInstitutionContext;

const KPI_KEYS = [
  'totalRegisteredMembers',
  'activeCoveredMembers',
  'pendingEnrollmentConfirmations',
  'suspendedOrExpiredMemberships',
  'participatingSchools',
  'registeredHospitals',
  'pendingEnrollmentBatches',
  'failedOrRejectedRows',
  'pendingPreAuthorizations',
  'pendingClaims',
  'approvedClaimsAwaitingSettlement',
  'overdueOperationalTasks',
] as const;

function chainable(result: { data: any; error?: any }) {
  const chain: any = {
    select: jest.fn(() => chain),
    eq: jest.fn(() => chain),
    or: jest.fn(() => chain),
    in: jest.fn(() => chain),
    ilike: jest.fn(() => chain),
    order: jest.fn(() => chain),
    limit: jest.fn(() => Promise.resolve(result)),
    maybeSingle: jest.fn(() => Promise.resolve(result)),
    single: jest.fn(() => Promise.resolve(result)),
    then: undefined as any,
  };
  // Allow awaiting the query builder itself
  chain.then = (resolve: any, reject: any) => Promise.resolve(result).then(resolve, reject);
  return chain;
}

describe('HMO interactive KPI detail endpoint data layer', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    jest.restoreAllMocks();
  });

  it('rejects unsupported kpiKey', async () => {
    await expect(
      hmoPortalService.getKpiDetail(baseCtx, { kpiKey: 'notARealKpi' }),
    ).rejects.toThrow(/Unsupported KPI key/);
  });

  it('exposes all 12 dashboard KPI keys with columns and module links', async () => {
    jest.spyOn(hmoPortalService as any, 'buildKpiDetailRows').mockResolvedValue([]);

    for (const kpiKey of KPI_KEYS) {
      const data = await hmoPortalService.getKpiDetail(baseCtx, { kpiKey, page: 1, pageSize: 10 });
      expect(data.kpiKey).toBe(kpiKey);
      expect(data.label).toBeTruthy();
      expect(data.description).toBeTruthy();
      expect(data.moduleTab).toBeTruthy();
      expect(data.dataSource).toBeTruthy();
      expect(Array.isArray(data.columns)).toBe(true);
      expect(data.columns.length).toBeGreaterThan(0);
      expect(data.total).toBe(0);
      expect(data.rows).toEqual([]);
    }
  });

  it('applies search + pagination without inventing rows', async () => {
    const rows = [
      { memberId: 'm1', fullName: 'Ada Lovelace', membershipStatus: 'active' },
      { memberId: 'm2', fullName: 'Grace Hopper', membershipStatus: 'active' },
      { memberId: 'm3', fullName: 'Alan Turing', membershipStatus: 'suspended' },
    ];
    jest.spyOn(hmoPortalService as any, 'buildKpiDetailRows').mockResolvedValue(rows);

    const page1 = await hmoPortalService.getKpiDetail(baseCtx, {
      kpiKey: 'totalRegisteredMembers',
      page: 1,
      pageSize: 2,
    });
    expect(page1.total).toBe(3);
    expect(page1.rows).toHaveLength(2);
    expect(page1.rows[0].memberId).toBe('m1');

    const searched = await hmoPortalService.getKpiDetail(baseCtx, {
      kpiKey: 'totalRegisteredMembers',
      page: 1,
      pageSize: 25,
      search: 'hopper',
    });
    expect(searched.total).toBe(1);
    expect(searched.rows[0].fullName).toBe('Grace Hopper');
  });

  it('scopes overdue tasks by provider_id and OPEN + past due_at', async () => {
    const now = Date.now();
    const tasks = [
      {
        id: 'task-overdue',
        title: 'Reconcile batch',
        status: 'OPEN',
        due_at: new Date(now - 2 * 86400000).toISOString(),
        created_at: new Date(now - 5 * 86400000).toISOString(),
        assignee_role: 'HMO_OPS',
        priority: 'high',
      },
      {
        id: 'task-future',
        title: 'Future review',
        status: 'OPEN',
        due_at: new Date(now + 2 * 86400000).toISOString(),
        created_at: new Date(now).toISOString(),
        assignee_role: 'HMO_OPS',
        priority: 'normal',
      },
    ];

    (supabaseAdmin.from as jest.Mock).mockImplementation((table: string) => {
      if (table === 'hw_hmo_tasks') {
        return chainable({ data: tasks, error: null });
      }
      return chainable({ data: [], error: null });
    });

    const data = await hmoPortalService.getKpiDetail(baseCtx, {
      kpiKey: 'overdueOperationalTasks',
      page: 1,
      pageSize: 25,
    });

    expect(data.total).toBe(1);
    expect(data.rows[0].taskReference).toBe('task-overdue');
    expect(data.rows[0].daysOverdue).toBeGreaterThanOrEqual(1);
    expect(supabaseAdmin.from).toHaveBeenCalledWith('hw_hmo_tasks');
  });

  it('maps active covered members from listEnrollments(status=active)', async () => {
    jest.spyOn(hmoPortalService, 'listEnrollments').mockResolvedValue([
      {
        id: 'enr-1',
        memberId: 'mem-1',
        member: { fullName: 'Ada Lovelace' },
        planName: 'Gold',
        periodStart: '2026-01-01',
        periodEnd: '2026-12-31',
        schoolName: 'Leadway School',
        status: 'active',
        enrolmentReference: 'ENR-1',
      },
    ] as any);

    const data = await hmoPortalService.getKpiDetail(baseCtx, {
      kpiKey: 'activeCoveredMembers',
      page: 1,
      pageSize: 25,
    });

    expect(hmoPortalService.listEnrollments).toHaveBeenCalledWith(
      expect.objectContaining({ hmoProviderId: 'prov-leadway-1' }),
      { status: 'active' },
    );
    expect(data.total).toBe(1);
    expect(data.rows[0]).toMatchObject({
      memberId: 'mem-1',
      fullName: 'Ada Lovelace',
      plan: 'Gold',
      coverageStatus: 'active',
    });
  });

  it('caps pageSize at 100 and floors page at 1', async () => {
    jest.spyOn(hmoPortalService as any, 'buildKpiDetailRows').mockResolvedValue(
      Array.from({ length: 5 }, (_, i) => ({ id: i })),
    );
    const data = await hmoPortalService.getKpiDetail(baseCtx, {
      kpiKey: 'pendingClaims',
      page: 0,
      pageSize: 500,
    });
    expect(data.page).toBe(1);
    expect(data.pageSize).toBe(100);
  });
});
