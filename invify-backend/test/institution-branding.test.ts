import {
  INVIFY_DEFAULT_PRIMARY,
  assertHexColor,
  brandingFromMetadata,
  brandingPayloadForAgent,
  brandingRecordFromInput,
  isValidHexColor,
  normalizeHexColor,
} from '../src/modules/agent-portal/services/institution-branding';

describe('institution branding', () => {
  test('accepts six-digit HEX with or without hash and normalizes to uppercase', () => {
    expect(normalizeHexColor('2457c5')).toBe('#2457C5');
    expect(normalizeHexColor('#008060')).toBe('#008060');
    expect(normalizeHexColor('#6b21a8')).toBe('#6B21A8');
    expect(isValidHexColor('#D97706')).toBe(true);
    expect(isValidHexColor('DC2626')).toBe(true);
  });

  test('rejects invalid HEX strings', () => {
    expect(isValidHexColor('red')).toBe(false);
    expect(isValidHexColor('#FFF')).toBe(false);
    expect(isValidHexColor('#GGGGGG')).toBe(false);
    expect(isValidHexColor('')).toBe(false);
    expect(() => assertHexColor('blue')).toThrow(/six-digit HEX/);
  });

  test('defaults old institutions without colour to Invify blue', () => {
    const theme = brandingFromMetadata({});
    expect(theme.primary_color).toBe(INVIFY_DEFAULT_PRIMARY);
    expect(theme.source).toBe('default');
    expect(theme.branding_enabled).toBe(false);
  });

  test('institution A branding never leaks into institution B fixtures', () => {
    const agentA = {
      id: 'inst-a',
      agent_profiles: [{ regulatory_metadata: { branding: { primary_color: '#2457C5', branding_enabled: true } } }],
    };
    const agentB = {
      id: 'inst-b',
      agent_profiles: [{ regulatory_metadata: { branding: { primary_color: '#DC2626', branding_enabled: true } } }],
    };
    const a = brandingPayloadForAgent(agentA);
    const b = brandingPayloadForAgent(agentB);
    expect(a.institution_id).toBe('inst-a');
    expect(b.institution_id).toBe('inst-b');
    expect(a.primary_color).toBe('#2457C5');
    expect(b.primary_color).toBe('#DC2626');
    expect(a.primary_color).not.toBe(b.primary_color);
  });

  test('branding record persists validated primary colour only', () => {
    const record = brandingRecordFromInput({ primaryColor: '008060' });
    expect(record.primary_color).toBe('#008060');
    expect(record.branding_enabled).toBe(true);
    expect(() => brandingRecordFromInput({ primaryColor: '#12' })).toThrow();
  });
});
