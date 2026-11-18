<template>
  <q-btn-dropdown
    flat
    dense
    round
    size="sm"
    :icon="currentIcon"
    :color="currentColor"
    :aria-label="`Appearance: ${currentLabel}. Change theme`"
    data-testid="theme-appearance-selector"
  >
    <q-tooltip class="bg-panel text-main border-main" style="font-size: 11px; border: 1px solid var(--enterprise-border);">
      Appearance: {{ currentLabel }}
    </q-tooltip>

    <q-list :dark="prefs.isDarkMode" class="bg-panel text-main" style="min-width: 180px;" data-testid="theme-appearance-menu">
      <q-item-label header class="text-muted text-caption text-weight-bold">Appearance</q-item-label>
      <q-item
        v-for="option in options"
        :key="option.value"
        clickable
        v-close-popup
        :active="appearance === option.value"
        active-class="bg-subpanel"
        :aria-current="appearance === option.value ? 'true' : undefined"
        @click="setAppearance(option.value)"
        :data-testid="`theme-option-${option.value}`"
      >
        <q-item-section avatar>
          <q-icon :name="option.icon" :color="appearance === option.value ? 'teal-4' : 'grey-5'" />
        </q-item-section>
        <q-item-section>
          <q-item-label>{{ option.label }}</q-item-label>
          <q-item-label caption class="text-muted">{{ option.hint }}</q-item-label>
        </q-item-section>
        <q-item-section side v-if="appearance === option.value">
          <q-icon name="check" color="teal-4" size="xs" />
        </q-item-section>
      </q-item>
    </q-list>
  </q-btn-dropdown>
</template>

<script setup>
import { computed } from 'vue'
import { useOperatorPreferences } from '../composables/useOperatorPreferences'

const { prefs, appearance, setAppearance } = useOperatorPreferences()

const options = [
  { value: 'light', label: 'Light', icon: 'light_mode', hint: 'Bright surfaces' },
  { value: 'dark', label: 'Dark', icon: 'dark_mode', hint: 'Default Invify look' },
  { value: 'system', label: 'System', icon: 'desktop_windows', hint: 'Match device setting' },
]

const current = computed(() => options.find((o) => o.value === appearance.value) || options[1])
const currentIcon = computed(() => current.value.icon)
const currentLabel = computed(() => current.value.label)
const currentColor = computed(() => {
  if (appearance.value === 'light') return 'amber-6'
  if (appearance.value === 'system') return 'blue-4'
  return 'teal-3'
})
</script>
