import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { Dark } from 'quasar'

const STORAGE_KEY = 'invify_institute_appearance'
const appearance = ref('system')
let media = null
let mediaHandler = null
let subscribers = 0

function readStored() {
  try {
    const raw = String(localStorage.getItem(STORAGE_KEY) || 'system').toLowerCase()
    if (raw === 'light' || raw === 'dark' || raw === 'system') return raw
  } catch {}
  return 'system'
}

function systemPrefersDark() {
  if (typeof window === 'undefined' || !window.matchMedia) return true
  return window.matchMedia('(prefers-color-scheme: dark)').matches
}

function applyAppearance(mode) {
  const dark = mode === 'dark' || (mode === 'system' && systemPrefersDark())
  Dark.set(dark)
  if (typeof document !== 'undefined') {
    document.body.classList.toggle('theme-light', !dark)
    document.body.classList.toggle('theme-dark', dark)
    document.body.classList.toggle('institute-shell', true)
    document.body.classList.toggle('institute-theme-light', !dark)
    document.body.classList.toggle('institute-theme-dark', dark)
  }
}

function bindMedia() {
  if (typeof window === 'undefined' || !window.matchMedia) return
  media = window.matchMedia('(prefers-color-scheme: dark)')
  mediaHandler = () => {
    if (appearance.value === 'system') applyAppearance('system')
  }
  if (media.addEventListener) media.addEventListener('change', mediaHandler)
  else if (media.addListener) media.addListener(mediaHandler)
}

function unbindMedia() {
  if (!media || !mediaHandler) return
  if (media.removeEventListener) media.removeEventListener('change', mediaHandler)
  else if (media.removeListener) media.removeListener(mediaHandler)
}

export function useInstituteAppearance() {
  const isDark = computed(() => {
    if (appearance.value === 'light') return false
    if (appearance.value === 'dark') return true
    return systemPrefersDark()
  })

  function setAppearance(mode) {
    const next = mode === 'light' || mode === 'dark' ? mode : 'system'
    appearance.value = next
    try { localStorage.setItem(STORAGE_KEY, next) } catch {}
    applyAppearance(next)
  }

  onMounted(() => {
    subscribers += 1
    appearance.value = readStored()
    applyAppearance(appearance.value)
    if (subscribers === 1) bindMedia()
  })

  onUnmounted(() => {
    subscribers = Math.max(0, subscribers - 1)
    if (subscribers === 0) unbindMedia()
  })

  watch(appearance, (mode) => applyAppearance(mode))

  return {
    appearance,
    isDark,
    setAppearance,
  }
}
