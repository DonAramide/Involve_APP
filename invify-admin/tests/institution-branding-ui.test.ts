import fs from 'fs'
import path from 'path'
import { isValidHexColor, normalizeHexColor, INVIFY_DEFAULT_PRIMARY } from '../src/utils/institutionBranding'

describe('institution branding UI and routes', () => {
  const routes = fs.readFileSync(path.join(__dirname, '../src/router/routes.js'), 'utf8')
  const layout = fs.readFileSync(path.join(__dirname, '../src/layouts/MainLayout.vue'), 'utf8')
  const onboard = fs.readFileSync(path.join(__dirname, '../src/pages/admin/AgentOnboardingPage.vue'), 'utf8')
  const brandFields = fs.readFileSync(path.join(__dirname, '../src/pages/admin/components/InstitutionBrandIdentityFields.vue'), 'utf8')
  const agentLayout = fs.readFileSync(path.join(__dirname, '../src/layouts/AgentLayout.vue'), 'utf8')
  const app = fs.readFileSync(path.join(__dirname, '../../invify-backend/src/app.ts'), 'utf8')

  test('canonical admin route is /admin/institute with legacy redirect', () => {
    expect(routes).toContain("path: 'admin/institute'")
    expect(routes).toMatch(/path:\s*'admin\/agents'[\s\S]*redirect/)
    expect(routes).toContain("path: 'admin/agents/commissions'")
    expect(layout).toContain("path: '/admin/institute'")
    expect(layout).not.toMatch(/Institute Governance & Onboarding',\s*path: '\/admin\/agents'/)
  })

  test('provision form includes brand identity fields and HEX validation', () => {
    expect(brandFields).toContain('INSTITUTION BRAND IDENTITY')
    expect(onboard).toContain('InstitutionBrandIdentityFields')
    expect(onboard).toContain('primaryColor')
    expect(onboard).toContain('/branding')
    expect(isValidHexColor('#2457C5')).toBe(true)
    expect(normalizeHexColor('dc2626')).toBe('#DC2626')
    expect(isValidHexColor('#fff')).toBe(false)
    expect(INVIFY_DEFAULT_PRIMARY).toBe('#1A73E8')
  })

  test('institute portal applies session branding variables without client institution id', () => {
    expect(agentLayout).toContain('useInstituteBranding')
    expect(agentLayout).toContain('brandStyle')
    expect(agentLayout).toContain('clearInstituteBrandingCache')
    expect(app).toContain("app.get('/api/agent/branding'")
    expect(app).toContain("patch', '/agents/:id/branding'")
    expect(app).not.toMatch(/FEE_ORCHESTRATION_LIVE\s*=\s*['"]true['"]/)
  })
})
