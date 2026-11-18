/**
 * Theme appearance preference selection + persistence tests.
 * Node/Jest environment — localStorage and matchMedia are stubbed.
 */

type Appearance = 'light' | 'dark' | 'system'

function normalizeAppearance(raw: unknown, fallbackIsDarkMode = true): Appearance {
  const value = String(raw || '').trim().toLowerCase()
  if (value === 'light' || value === 'dark' || value === 'system') return value
  if (typeof fallbackIsDarkMode === 'boolean') {
    return fallbackIsDarkMode ? 'dark' : 'light'
  }
  return 'dark'
}

function resolveIsDarkMode(appearance: Appearance, systemDark: boolean): boolean {
  if (appearance === 'light') return false
  if (appearance === 'dark') return true
  return systemDark
}

describe('Invify theme appearance preference', () => {
  const STORAGE_KEY = 'invify_enterprise_operator_prefs'
  let store: Record<string, string>

  beforeEach(() => {
    store = {}
    // @ts-expect-error test stub
    global.localStorage = {
      getItem: (k: string) => (k in store ? store[k] : null),
      setItem: (k: string, v: string) => {
        store[k] = String(v)
      },
      removeItem: (k: string) => {
        delete store[k]
      },
      clear: () => {
        store = {}
      },
    }
  })

  it('defaults to dark when no preference is stored', () => {
    const appearance = normalizeAppearance(undefined, true)
    expect(appearance).toBe('dark')
    expect(resolveIsDarkMode(appearance, false)).toBe(true)
  })

  it('migrates legacy isDarkMode=false to light appearance', () => {
    expect(normalizeAppearance(undefined, false)).toBe('light')
    expect(resolveIsDarkMode('light', true)).toBe(false)
  })

  it('system mode follows prefers-color-scheme', () => {
    expect(resolveIsDarkMode('system', true)).toBe(true)
    expect(resolveIsDarkMode('system', false)).toBe(false)
  })

  it('persists appearance across simulated refresh', () => {
    const prefs = {
      appearance: 'light' as Appearance,
      isDarkMode: false,
      sidebarCollapsed: false,
    }
    localStorage.setItem(STORAGE_KEY, JSON.stringify(prefs))

    const raw = localStorage.getItem(STORAGE_KEY)
    expect(raw).toBeTruthy()
    const parsed = JSON.parse(String(raw))
    const appearance = normalizeAppearance(parsed.appearance, parsed.isDarkMode)
    expect(appearance).toBe('light')
    expect(resolveIsDarkMode(appearance, true)).toBe(false)
  })

  it('persists system mode and re-resolves after OS change', () => {
    localStorage.setItem(
      STORAGE_KEY,
      JSON.stringify({ appearance: 'system', isDarkMode: true }),
    )
    const parsed = JSON.parse(String(localStorage.getItem(STORAGE_KEY)))
    const appearance = normalizeAppearance(parsed.appearance, parsed.isDarkMode)
    expect(appearance).toBe('system')
    expect(resolveIsDarkMode(appearance, false)).toBe(false)
    expect(resolveIsDarkMode(appearance, true)).toBe(true)
  })

  it('rejects unknown appearance values and falls back safely', () => {
    expect(normalizeAppearance('neon', true)).toBe('dark')
    expect(normalizeAppearance('neon', false)).toBe('light')
  })
})
