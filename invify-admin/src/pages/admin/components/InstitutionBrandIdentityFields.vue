<template>
  <div class="brand-identity column op-gap-10">
    <div class="text-caption text-weight-bold text-muted" style="font-size: 10px; letter-spacing: 0.6px;">INSTITUTION BRAND IDENTITY</div>
    <div class="row q-col-gutter-sm items-start">
      <div class="col-12 col-sm-5 column op-gap-8">
        <div class="row items-center op-gap-8">
          <input
            :value="normalizedPicker"
            type="color"
            class="brand-picker"
            aria-label="Primary brand colour picker"
            @input="onPicker($event.target.value)"
          />
          <q-input
            :model-value="hexDraft"
            :dark="dark"
            filled
            dense
            class="col bg-panel-darker text-caption"
            label="HEX Colour Code *"
            placeholder="#2457C5"
            :error="Boolean(error)"
            :error-message="error"
            hide-bottom-space
            @update:model-value="onHex"
          />
        </div>
        <div class="text-caption text-muted" style="font-size: 10px;">
          Six-digit HEX. Leading # is optional. Stored as uppercase with #.
        </div>
      </div>
      <div class="col-12 col-sm-7">
        <div class="brand-preview" :style="previewVars">
          <div class="brand-preview__header row items-center op-gap-8">
            <q-avatar size="22px" class="bg-white">
              <img v-if="logoUrl" :src="logoUrl" alt="" style="object-fit: contain;" />
              <q-icon v-else name="account_balance" size="14px" color="grey-7" />
            </q-avatar>
            <span class="text-weight-bold ellipsis" style="font-size: 11px;">{{ institutionName || 'Institution Portal' }}</span>
            <span class="brand-preview__nav">Dashboard</span>
            <span class="brand-preview__nav is-active">Finance</span>
          </div>
          <div class="row op-gap-6 q-px-sm q-py-sm">
            <div class="brand-preview__kpi col">KPI</div>
            <div class="brand-preview__kpi col">Highlight</div>
            <button type="button" class="brand-preview__btn">Primary action</button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { computed } from 'vue'
import { deriveBrandTheme, isValidHexColor, normalizeHexColor, INVIFY_DEFAULT_PRIMARY } from '../../../utils/institutionBranding'

const props = defineProps({
  modelValue: { type: String, default: INVIFY_DEFAULT_PRIMARY },
  logoUrl: { type: String, default: '' },
  institutionName: { type: String, default: '' },
  dark: { type: Boolean, default: true },
})
const emit = defineEmits(['update:modelValue', 'update:valid'])

const hexDraft = computed(() => String(props.modelValue || '').toUpperCase())
const error = computed(() => {
  if (!hexDraft.value) return 'Primary brand colour is required'
  return isValidHexColor(hexDraft.value) ? '' : 'Enter a valid six-digit HEX colour such as #2457C5'
})
const normalizedPicker = computed(() => normalizeHexColor(props.modelValue) || INVIFY_DEFAULT_PRIMARY)
const previewVars = computed(() => deriveBrandTheme(normalizedPicker.value).css_variables)

function commit(value) {
  const next = String(value || '').toUpperCase()
  emit('update:modelValue', next.startsWith('#') || next.length === 0 ? next : `#${next}`)
  emit('update:valid', isValidHexColor(next))
}
function onPicker(value) {
  commit(normalizeHexColor(value) || value)
}
function onHex(value) {
  commit(value)
}
</script>

<style scoped>
.brand-picker {
  width: 42px;
  height: 36px;
  border: 1px solid var(--institute-border, #2a3339);
  border-radius: 8px;
  padding: 0;
  background: transparent;
  cursor: pointer;
}
.brand-preview {
  border-radius: 10px;
  overflow: hidden;
  border: 1px solid color-mix(in srgb, var(--institution-primary, #1A73E8) 40%, transparent);
  background: #0b1220;
  color: #e2e8f0;
}
.brand-preview__header {
  background: var(--institution-primary, #1A73E8);
  color: var(--institution-primary-contrast, #fff);
  padding: 8px 10px;
}
.brand-preview__nav {
  font-size: 10px;
  opacity: 0.8;
  margin-left: 8px;
}
.brand-preview__nav.is-active {
  opacity: 1;
  border-bottom: 2px solid var(--institution-primary-contrast, #fff);
}
.brand-preview__kpi {
  background: var(--institution-primary-soft, rgba(26,115,232,0.15));
  color: var(--institution-primary, #1A73E8);
  border-radius: 8px;
  padding: 8px;
  font-size: 10px;
  font-weight: 700;
}
.brand-preview__btn {
  border: 0;
  border-radius: 8px;
  padding: 8px 10px;
  font-size: 10px;
  font-weight: 700;
  cursor: default;
  background: var(--institution-primary, #1A73E8);
  color: var(--institution-primary-contrast, #fff);
}
</style>
