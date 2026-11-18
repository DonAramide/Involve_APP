import { computed, watch } from 'vue'
import { cacheKeyForInstitution, deriveBrandTheme, INVIFY_DEFAULT_PRIMARY } from '../utils/institutionBranding'

function readCached(institutionId) {
  if (!institutionId) return null
  try {
    const raw = sessionStorage.getItem(cacheKeyForInstitution(institutionId))
    return raw ? JSON.parse(raw) : null
  } catch {
    return null
  }
}

function writeCached(institutionId, branding) {
  if (!institutionId) return
  try {
    sessionStorage.setItem(cacheKeyForInstitution(institutionId), JSON.stringify(branding))
  } catch {}
}

export function clearInstituteBrandingCache(institutionId) {
  try {
    if (institutionId) sessionStorage.removeItem(cacheKeyForInstitution(institutionId))
    Object.keys(sessionStorage)
      .filter((key) => key.startsWith('invify_institute_branding:'))
      .forEach((key) => {
        if (!institutionId) sessionStorage.removeItem(key)
      })
  } catch {}
}

export function useInstituteBranding(agentInfo) {
  const branding = computed(() => {
    const info = agentInfo.value || {}
    const id = info.id || info.agent_id || info.institution_id
    const live = info.branding || info.identity?.branding || readCached(id)
    const theme = deriveBrandTheme(live?.primary_color || live?.primaryColor || INVIFY_DEFAULT_PRIMARY)
    if (id && live) writeCached(id, { ...theme, institution_id: id })
    return {
      ...theme,
      institution_id: id || null,
      logo_url: info.logo_url || info.logoUrl || live?.logo_url || '',
      source: live?.source || theme.source,
    }
  })

  const brandStyle = computed(() => branding.value.css_variables)

  watch(branding, (next) => {
    if (typeof document === 'undefined') return
    const root = document.querySelector('.institute-shell') || document.body
    Object.entries(next.css_variables || {}).forEach(([key, value]) => {
      root.style.setProperty(key, value)
    })
  }, { immediate: true })

  return { branding, brandStyle }
}
