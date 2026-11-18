import fs from 'fs'
import path from 'path'

describe('HMO finance analytics UI', () => {
  const panel = fs.readFileSync(
    path.join(__dirname, '../src/pages/agent/components/HmoFinanceAnalyticsPanel.vue'),
    'utf8',
  )
  const dashboard = fs.readFileSync(
    path.join(__dirname, '../src/pages/agent/AgentDashboardPage.vue'),
    'utf8',
  )
  const layout = fs.readFileSync(
    path.join(__dirname, '../src/layouts/AgentLayout.vue'),
    'utf8',
  )
  const controller = fs.readFileSync(
    path.join(__dirname, '../../invify-backend/src/modules/agent-portal/agent.controller.ts'),
    'utf8',
  )
  const app = fs.readFileSync(
    path.join(__dirname, '../../invify-backend/src/app.ts'),
    'utf8',
  )
  const readModel = fs.readFileSync(
    path.join(__dirname, '../../invify-backend/src/modules/agent-portal/services/agent-fee-read-model.ts'),
    'utf8',
  )

  test('finance tab uses the analytics panel and keeps shadow-mode copy', () => {
    expect(dashboard).toContain('HmoFinanceAnalyticsPanel')
    expect(dashboard).toContain('name="finance"')
    expect(panel).toContain('SHADOW')
    expect(panel).toContain('not withdrawable cash')
    expect(panel).toContain('Total assessed institute share')
    expect(panel).toContain('Pending payable')
    expect(panel).toContain('Pending earnings')
    expect(panel).toContain('Not yet available')
    expect(panel).toContain('Legacy wallet available')
    expect(panel).toContain('Total fee transactions')
    expect(panel).toContain('Institute fee share trend')
    expect(panel).toContain('Transaction volume and fee assessment')
    expect(panel).toContain('Fee distribution')
    expect(panel).toContain('Institution earnings breakdown')
    expect(panel).toContain('Payable and earnings status')
    expect(panel).toContain('Recent institute fee shares')
    expect(panel).toContain('Recent withdrawals')
    expect(panel).toContain('Wallet Center')
    expect(panel).toContain('Spendable wallet')
    expect(panel).toContain('Accounting')
    expect(panel).not.toMatch(/fake transaction|mock naira|fabricated chart/i)
    expect(panel).toContain('No sample revenue is shown')
  })

  test('institute appearance supports light, dark, and system', () => {
    expect(layout).toContain("setAppearance('light')")
    expect(layout).toContain("setAppearance('dark')")
    expect(layout).toContain("setAppearance('system')")
    expect(layout).toContain('useInstituteAppearance')
  })

  test('analytics endpoint is GET-only and does not enable live fees or payouts', () => {
    expect(app).toContain("app.get('/api/agent/finance-analytics'")
    expect(app).not.toMatch(/app\.post\('\/api\/agent\/finance-analytics'/)
    expect(controller).toContain('getFinanceAnalytics')
    expect(controller).toContain('read_only: true')
    expect(controller).not.toMatch(/FEE_ORCHESTRATION_LIVE\s*=\s*'true'/)
    expect(controller).not.toMatch(/FEATURE_REAL_MONEY_PAYOUTS\s*=\s*'true'/)
    expect(readModel).toContain("process.env.FEE_ORCHESTRATION_LIVE === 'true'")
    expect(readModel).not.toMatch(/FEE_ORCHESTRATION_LIVE\s*=\s*['"]true['"]/)
  })
})
