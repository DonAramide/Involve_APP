// invify-admin/src/composables/useOperatorPreferences.js
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { logoutAuthenticatedSession } from '../auth/session'
import api from '../api'

const STORAGE_KEY = 'invify_enterprise_operator_prefs'
export const APPEARANCE_MODES = Object.freeze(['light', 'dark', 'system'])

function systemPrefersDark() {
  if (typeof window === 'undefined' || !window.matchMedia) return true
  return window.matchMedia('(prefers-color-scheme: dark)').matches
}

function normalizeAppearance(raw, fallbackIsDarkMode = true) {
  const value = String(raw || '').trim().toLowerCase()
  if (APPEARANCE_MODES.includes(value)) return value
  // Backward compatible: older prefs only stored isDarkMode boolean.
  if (typeof fallbackIsDarkMode === 'boolean') {
    return fallbackIsDarkMode ? 'dark' : 'light'
  }
  return 'dark'
}

function resolveIsDarkMode(appearance) {
  if (appearance === 'light') return false
  if (appearance === 'dark') return true
  return systemPrefersDark()
}

/**
 * Apply theme classes + Quasar dark plugin as early as possible (also used by index.html boot script).
 */
export function applyDocumentTheme(isDark) {
  if (typeof document === 'undefined') return
  const root = document.documentElement
  const body = document.body
  root.setAttribute('data-theme', isDark ? 'dark' : 'light')
  root.style.colorScheme = isDark ? 'dark' : 'light'
  if (!body) return
  if (isDark) {
    body.classList.add('theme-dark')
    body.classList.remove('theme-light')
  } else {
    body.classList.add('theme-light')
    body.classList.remove('theme-dark')
  }
}

/**
 * Stateful operator persistence logic preserving operational preferences, sidebar layout states,
 * and contextual session routing history across repeated workflow visits.
 */
const loadStoredPrefs = () => {
  const defaults = {
    activeWorkspace: 'fleet',
    activeTenantScope: 'global',
    sidebarCollapsed: false,
    sidebarWidth: 230,
    appearance: 'dark', // Default for users with no saved preference
    isDarkMode: true,
    pinnedViews: ['/fleet/overview', '/governance/compliance', '/observability/streams'],
    recentHistory: [],
    workspaceOrder: [],
    lastSyncedAt: null
  }

  let parsed = {}
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (raw) {
      parsed = JSON.parse(raw)
    }
  } catch (e) {
    console.warn('Unable to load stored operator preferences, loading absolute defaults.')
  }

  const rawWidth = Number(parsed.sidebarWidth)
  const appearance = normalizeAppearance(parsed.appearance, parsed.isDarkMode ?? defaults.isDarkMode)
  const isDarkMode = resolveIsDarkMode(appearance)

  const merged = {
    ...defaults,
    ...parsed,
    appearance,
    isDarkMode,
    activeTenantScope: parsed.activeTenantScope || 'global',
    sidebarWidth: Number.isFinite(rawWidth) ? Math.min(420, Math.max(180, rawWidth)) : defaults.sidebarWidth,
    pinnedViews: Array.isArray(parsed.pinnedViews) ? parsed.pinnedViews : defaults.pinnedViews,
    recentHistory: Array.isArray(parsed.recentHistory) ? parsed.recentHistory : defaults.recentHistory,
    workspaceOrder: Array.isArray(parsed.workspaceOrder) ? parsed.workspaceOrder : defaults.workspaceOrder
  }

  const hasToken = localStorage.getItem('invify_token')
  const isMfaCleared = localStorage.getItem('mfa_status_verified') !== 'false'

  if (!hasToken || !isMfaCleared) {
    merged.pinnedViews = defaults.pinnedViews
    merged.recentHistory = defaults.recentHistory
  }

  return merged
}

const prefs = ref(loadStoredPrefs())
const isSyncingBackend = ref(false)
const systemSchemeDark = ref(systemPrefersDark())

// Keep derived boolean in sync for existing call sites (`prefs.isDarkMode`).
watch(
  [() => prefs.value.appearance, systemSchemeDark],
  () => {
    const next = resolveIsDarkMode(prefs.value.appearance)
    if (prefs.value.isDarkMode !== next) {
      prefs.value.isDarkMode = next
    }
    applyDocumentTheme(next)
  },
  { immediate: true },
)

const savePreferencesLocally = () => {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(prefs.value))
  } catch (e) {
    console.error('Failed to serialize operator preferences to storage cache:', e)
  }
}

const syncPreferencesToBackend = async () => {
  isSyncingBackend.value = true
  try {
    prefs.value.lastSyncedAt = new Date().toISOString()
    savePreferencesLocally()
  } catch (err) {
    console.warn('Background operator preference profile sync deferred. Retaining local persistence layer.')
  } finally {
    isSyncingBackend.value = false
  }
}

const fetchPreferencesFromBackend = async () => {
  isSyncingBackend.value = true
  try {
    // Placeholder for remote profile merge.
  } catch (err) {
    // Graceful degradation back to local copy
  } finally {
    isSyncingBackend.value = false
  }
}

let syncTimeout = null
watch(() => prefs.value, () => {
  savePreferencesLocally()
  if (syncTimeout) clearTimeout(syncTimeout)
  syncTimeout = setTimeout(() => {
    syncPreferencesToBackend()
  }, 5000)
}, { deep: true })

let mediaQuery = null
let mediaListener = null

function bindSystemSchemeListener() {
  if (typeof window === 'undefined' || !window.matchMedia) return
  mediaQuery = window.matchMedia('(prefers-color-scheme: dark)')
  mediaListener = (event) => {
    systemSchemeDark.value = Boolean(event.matches)
  }
  if (mediaQuery.addEventListener) {
    mediaQuery.addEventListener('change', mediaListener)
  } else if (mediaQuery.addListener) {
    mediaQuery.addListener(mediaListener)
  }
}

function unbindSystemSchemeListener() {
  if (!mediaQuery || !mediaListener) return
  if (mediaQuery.removeEventListener) {
    mediaQuery.removeEventListener('change', mediaListener)
  } else if (mediaQuery.removeListener) {
    mediaQuery.removeListener(mediaListener)
  }
  mediaQuery = null
  mediaListener = null
}

// Bind once at module load for SPA lifetime (layouts mount/unmount freely).
if (typeof window !== 'undefined') {
  bindSystemSchemeListener()
}

export function useOperatorPreferences() {
  const appearance = computed(() => prefs.value.appearance || 'dark')
  const isDarkMode = computed(() => Boolean(prefs.value.isDarkMode))

  const setAppearance = (mode) => {
    const next = normalizeAppearance(mode, prefs.value.isDarkMode)
    prefs.value.appearance = next
    prefs.value.isDarkMode = resolveIsDarkMode(next)
    applyDocumentTheme(prefs.value.isDarkMode)
  }

  const setActiveWorkspace = (workspaceId) => {
    prefs.value.activeWorkspace = workspaceId
  }

  const setTenantScope = (tenantId) => {
    prefs.value.activeTenantScope = tenantId || 'global'
  }

  const toggleSidebarCollapse = () => {
    prefs.value.sidebarCollapsed = !prefs.value.sidebarCollapsed
  }

  const setSidebarWidth = (width) => {
    const next = Number(width)
    if (!Number.isFinite(next)) return
    prefs.value.sidebarWidth = Math.min(420, Math.max(180, Math.round(next)))
  }

  const togglePinView = (path) => {
    const index = prefs.value.pinnedViews.indexOf(path)
    if (index === -1) {
      prefs.value.pinnedViews.push(path)
    } else {
      prefs.value.pinnedViews.splice(index, 1)
    }
  }

  const isViewPinned = (path) => {
    return prefs.value.pinnedViews.includes(path)
  }

  const pushHistory = (routeObj) => {
    if (!routeObj || !routeObj.path) return
    if (routeObj.path.includes('catchAll')) return

    const item = {
      path: routeObj.path,
      label: routeObj.meta?.title || routeObj.path.split('/').pop() || 'Overview',
      timestamp: Date.now()
    }

    prefs.value.recentHistory = prefs.value.recentHistory.filter(h => h.path !== routeObj.path)
    prefs.value.recentHistory.unshift(item)

    if (prefs.value.recentHistory.length > 20) {
      prefs.value.recentHistory.pop()
    }
  }

  const clearHistory = () => {
    prefs.value.recentHistory = []
  }

  const setWorkspaceOrder = (orderArray) => {
    prefs.value.workspaceOrder = orderArray
  }

  const executeLogout = async () => {
    await logoutAuthenticatedSession(api, { redirect: true })
  }

  // Legacy binary toggle cycles Dark ↔ Light (keeps System reachable via selector).
  const toggleTheme = () => {
    setAppearance(prefs.value.isDarkMode ? 'light' : 'dark')
  }

  onMounted(() => {
    systemSchemeDark.value = systemPrefersDark()
    applyDocumentTheme(prefs.value.isDarkMode)
  })

  onUnmounted(() => {
    // Listener stays global for SPA; no-op unbind here to avoid races across layouts.
  })

  return {
    prefs,
    appearance,
    isDarkMode,
    isSyncingBackend,
    APPEARANCE_MODES,
    setAppearance,
    setActiveWorkspace,
    setTenantScope,
    toggleSidebarCollapse,
    setSidebarWidth,
    toggleTheme,
    togglePinView,
    isViewPinned,
    pushHistory,
    clearHistory,
    setWorkspaceOrder,
    executeLogout,
    fetchPreferencesFromBackend,
    applyDocumentTheme,
    // Test helpers
    _normalizeAppearance: normalizeAppearance,
    _resolveIsDarkMode: resolveIsDarkMode,
    _systemPrefersDark: systemPrefersDark,
  }
}

export const __themeTestUtils = {
  STORAGE_KEY,
  APPEARANCE_MODES,
  normalizeAppearance,
  resolveIsDarkMode,
  systemPrefersDark,
  applyDocumentTheme,
  loadStoredPrefs,
}
