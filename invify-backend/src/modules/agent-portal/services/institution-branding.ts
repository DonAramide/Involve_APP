export const INVIFY_DEFAULT_PRIMARY = '#1A73E8';

const HEX6 = /^#?[0-9A-Fa-f]{6}$/;

export type InstitutionBrandingInput = {
  primaryColor?: string | null;
  primary_color?: string | null;
  secondaryColor?: string | null;
  secondary_color?: string | null;
  accentColor?: string | null;
  accent_color?: string | null;
  brandingEnabled?: boolean | null;
  branding_enabled?: boolean | null;
};

export type InstitutionBrandTheme = {
  primary_color: string;
  secondary_color: string | null;
  accent_color: string | null;
  branding_enabled: boolean;
  source: 'institution' | 'default';
  contrast_color: string;
  hover_color: string;
  soft_color: string;
  focus_ring: string;
  css_variables: Record<string, string>;
};

export function isValidHexColor(value: unknown): boolean {
  return HEX6.test(String(value || '').trim());
}

export function normalizeHexColor(value: unknown): string | null {
  const raw = String(value || '').trim();
  if (!HEX6.test(raw)) return null;
  const hex = raw.startsWith('#') ? raw.slice(1) : raw;
  return `#${hex.toUpperCase()}`;
}

export function assertHexColor(value: unknown, field = 'primary_color'): string {
  const normalized = normalizeHexColor(value);
  if (!normalized) {
    const err: any = new Error(`${field} must be a six-digit HEX colour such as #2457C5`);
    err.status = 400;
    err.code = 'INVALID_HEX_COLOR';
    throw err;
  }
  return normalized;
}

function hexToRgb(hex: string): { r: number; g: number; b: number } {
  const h = hex.replace('#', '');
  return {
    r: parseInt(h.slice(0, 2), 16),
    g: parseInt(h.slice(2, 4), 16),
    b: parseInt(h.slice(4, 6), 16),
  };
}

function rgbToHex(r: number, g: number, b: number): string {
  const to = (n: number) => Math.max(0, Math.min(255, Math.round(n))).toString(16).padStart(2, '0');
  return `#${to(r)}${to(g)}${to(b)}`.toUpperCase();
}

function relativeLuminance(hex: string): number {
  const { r, g, b } = hexToRgb(hex);
  const lin = [r, g, b].map((c) => {
    const s = c / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2];
}

function mix(hex: string, toward: string, amount: number): string {
  const a = hexToRgb(hex);
  const b = hexToRgb(toward);
  return rgbToHex(
    a.r + (b.r - a.r) * amount,
    a.g + (b.g - a.g) * amount,
    a.b + (b.b - a.b) * amount,
  );
}

export function contrastColorFor(hex: string): string {
  return relativeLuminance(hex) > 0.55 ? '#0F172A' : '#FFFFFF';
}

export function deriveBrandTheme(
  primaryRaw?: string | null,
  extras: { secondary?: string | null; accent?: string | null; enabled?: boolean | null } = {},
): InstitutionBrandTheme {
  const primary = normalizeHexColor(primaryRaw) || INVIFY_DEFAULT_PRIMARY;
  const secondary = extras.secondary ? normalizeHexColor(extras.secondary) : null;
  const accent = extras.accent ? normalizeHexColor(extras.accent) : null;
  const configured = Boolean(normalizeHexColor(primaryRaw));
  const enabled = extras.enabled !== false && (configured || extras.enabled === true);
  const hover = mix(primary, '#000000', 0.18);
  const soft = mix(primary, '#FFFFFF', 0.82);
  const contrast = contrastColorFor(primary);
  const focus = `${primary}55`;
  return {
    primary_color: primary,
    secondary_color: secondary,
    accent_color: accent,
    branding_enabled: configured || enabled,
    source: configured ? 'institution' : 'default',
    contrast_color: contrast,
    hover_color: hover,
    soft_color: soft,
    focus_ring: focus,
    css_variables: {
      '--institution-primary': primary,
      '--institution-primary-hover': hover,
      '--institution-primary-soft': soft,
      '--institution-primary-contrast': contrast,
      '--institution-accent': accent || secondary || primary,
      '--institution-focus-ring': focus,
    },
  };
}

export function brandingFromMetadata(meta: any, columnFallback: InstitutionBrandingInput = {}): InstitutionBrandTheme {
  const stored = (meta && typeof meta === 'object' ? meta.branding : null) || {};
  return deriveBrandTheme(
    stored.primary_color || columnFallback.primary_color || columnFallback.primaryColor,
    {
      secondary: stored.secondary_color || columnFallback.secondary_color || columnFallback.secondaryColor,
      accent: stored.accent_color || columnFallback.accent_color || columnFallback.accentColor,
      enabled: stored.branding_enabled ?? columnFallback.branding_enabled ?? columnFallback.brandingEnabled,
    },
  );
}

export function brandingRecordFromInput(input: InstitutionBrandingInput, previous: Record<string, unknown> = {}) {
  const next = { ...previous };
  if (input.primaryColor !== undefined || input.primary_color !== undefined) {
    const value = input.primaryColor ?? input.primary_color;
    if (value === null || value === '') {
      next.primary_color = INVIFY_DEFAULT_PRIMARY;
    } else {
      next.primary_color = assertHexColor(value, 'primary_color');
    }
  }
  if (input.secondaryColor !== undefined || input.secondary_color !== undefined) {
    const value = input.secondaryColor ?? input.secondary_color;
    next.secondary_color = value ? assertHexColor(value, 'secondary_color') : null;
  }
  if (input.accentColor !== undefined || input.accent_color !== undefined) {
    const value = input.accentColor ?? input.accent_color;
    next.accent_color = value ? assertHexColor(value, 'accent_color') : null;
  }
  if (input.brandingEnabled !== undefined || input.branding_enabled !== undefined) {
    next.branding_enabled = Boolean(input.brandingEnabled ?? input.branding_enabled);
  } else if (next.primary_color) {
    next.branding_enabled = true;
  }
  return next;
}

export function brandingPayloadForAgent(agent: any) {
  const profile = Array.isArray(agent?.agent_profiles)
    ? agent.agent_profiles[0]
    : (agent?.agent_profiles || {});
  const theme = brandingFromMetadata(profile?.regulatory_metadata, {
    primary_color: agent?.primary_color || profile?.primary_color,
    secondary_color: agent?.secondary_color || profile?.secondary_color,
    accent_color: agent?.accent_color || profile?.accent_color,
    branding_enabled: agent?.branding_enabled ?? profile?.branding_enabled,
  });
  return {
    institution_id: agent?.id || null,
    agent_id: agent?.id || null,
    ...theme,
  };
}
