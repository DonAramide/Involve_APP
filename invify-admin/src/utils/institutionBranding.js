export const INVIFY_DEFAULT_PRIMARY = '#1A73E8'
const HEX6 = /^#?[0-9A-Fa-f]{6}$/

export function isValidHexColor(value) {
  return HEX6.test(String(value || '').trim())
}

export function normalizeHexColor(value) {
  const raw = String(value || '').trim()
  if (!HEX6.test(raw)) return null
  const hex = raw.startsWith('#') ? raw.slice(1) : raw
  return `#${hex.toUpperCase()}`
}

function hexToRgb(hex) {
  const h = String(hex || '').replace('#', '')
  return {
    r: parseInt(h.slice(0, 2), 16),
    g: parseInt(h.slice(2, 4), 16),
    b: parseInt(h.slice(4, 6), 16),
  }
}

function rgbToHex(r, g, b) {
  const to = (n) => Math.max(0, Math.min(255, Math.round(n))).toString(16).padStart(2, '0')
  return `#${to(r)}${to(g)}${to(b)}`.toUpperCase()
}

function mix(hex, toward, amount) {
  const a = hexToRgb(hex)
  const b = hexToRgb(toward)
  return rgbToHex(a.r + (b.r - a.r) * amount, a.g + (b.g - a.g) * amount, a.b + (b.b - a.b) * amount)
}

export function contrastColorFor(hex) {
  const { r, g, b } = hexToRgb(hex)
  const lin = [r, g, b].map((c) => {
    const s = c / 255
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4
  })
  const luminance = 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
  return luminance > 0.55 ? '#0F172A' : '#FFFFFF'
}

export function deriveBrandTheme(primaryRaw) {
  const primary = normalizeHexColor(primaryRaw) || INVIFY_DEFAULT_PRIMARY
  const hover = mix(primary, '#000000', 0.18)
  const soft = mix(primary, '#FFFFFF', 0.82)
  const contrast = contrastColorFor(primary)
  return {
    primary_color: primary,
    hover_color: hover,
    soft_color: soft,
    contrast_color: contrast,
    focus_ring: `${primary}55`,
    css_variables: {
      '--institution-primary': primary,
      '--institution-primary-hover': hover,
      '--institution-primary-soft': soft,
      '--institution-primary-contrast': contrast,
      '--institution-accent': primary,
      '--institution-focus-ring': `${primary}55`,
    },
  }
}

export function cacheKeyForInstitution(institutionId) {
  return `invify_institute_branding:${institutionId || 'unknown'}`
}
