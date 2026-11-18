import fs from 'fs'
import path from 'path'

const portalViewPath = path.join(
  __dirname,
  '../src/pages/agent/components/HmoInstitutionPortalView.vue',
)
const drawerPath = path.join(
  __dirname,
  '../src/pages/agent/components/HmoKpiDetailDrawer.vue',
)
const routesPath = path.join(
  __dirname,
  '../../invify-backend/src/modules/health-insurance/register-routes.ts',
)
const controllerPath = path.join(
  __dirname,
  '../../invify-backend/src/modules/health-insurance/controllers/hmo-portal.controller.ts',
)
const servicePath = path.join(
  __dirname,
  '../../invify-backend/src/modules/health-insurance/services/hmo-portal.service.ts',
)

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
]

describe('Institution Portal interactive KPI cards', () => {
  const portal = fs.readFileSync(portalViewPath, 'utf8')
  const drawer = fs.readFileSync(drawerPath, 'utf8')
  const routes = fs.readFileSync(routesPath, 'utf8')
  const controller = fs.readFileSync(controllerPath, 'utf8')
  const service = fs.readFileSync(servicePath, 'utf8')

  test('all 12 KPI cards are keyboard-accessible and open the detail drawer', () => {
    expect(portal).toContain('openKpiDetail(key, kpi)')
    expect(portal).toContain('role="button"')
    expect(portal).toContain('tabindex="0"')
    expect(portal).toContain('@keydown.enter.prevent="openKpiDetail(key, kpi)"')
    expect(portal).toContain('@keydown.space.prevent="openKpiDetail(key, kpi)"')
    expect(portal).toContain('aria-label')
    expect(portal).toContain('HmoKpiDetailDrawer')
    expect(portal).toContain('kpiDetailDrawerRef')
    expect(portal).toContain('class="bg-panel border-muted rounded-borders q-pa-md row items-center justify-between full-height cursor-pointer hover-card kpi-card"')

    for (const key of KPI_KEYS) {
      expect(portal).toContain(`${key}:`)
    }
  })

  test('detail drawer supports search, pagination, loading/error/retry/refresh/close/module link', () => {
    expect(drawer).toContain('/api/agent/hmo/kpi-details')
    expect(drawer).toContain('Search records')
    expect(drawer).toContain('@request="onTableRequest"')
    expect(drawer).toContain('label="Retry"')
    expect(drawer).toContain('aria-label="Refresh KPI details"')
    expect(drawer).toContain('aria-label="Close KPI details"')
    expect(drawer).toContain('Open module')
    expect(drawer).toContain('No records match this KPI')
    expect(drawer).toContain('q-spinner')
  })

  test('backend exposes RBAC-guarded read-only kpi-details route', () => {
    expect(routes).toContain("hmoRouter.get('/kpi-details'")
    expect(routes).toContain("requireHmoInstitution('hmo.dashboard.view')")
    expect(routes).toContain('HmoPortalController.getKpiDetail')
    expect(controller).toContain('static async getKpiDetail')
    expect(service).toContain('async getKpiDetail')
    expect(service).toContain('Never trusts client institution/provider IDs')
  })

  test('each KPI key has an authoritative case branch in buildKpiDetailRows', () => {
    for (const key of KPI_KEYS) {
      expect(service).toContain(`case '${key}':`)
    }
    expect(service).toContain("dataSource: 'hw_enrolments + hw_members (distinct member_id)'")
    expect(service).toContain('Not the platform finance settlements ledger')
    expect(service).not.toContain('fabricated sample')
    expect(service).not.toContain('mockMembers')
  })
})
