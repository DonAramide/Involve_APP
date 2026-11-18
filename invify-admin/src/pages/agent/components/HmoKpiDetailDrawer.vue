<template>
  <q-drawer
    v-model="isOpen"
    side="right"
    overlay
    elevated
    :behavior="$q.screen.lt.md ? 'mobile' : 'desktop'"
    :width="drawerWidth"
    class="bg-panel-darker text-main border-left kpi-detail-drawer"
    aria-label="KPI detail panel"
  >
    <div class="column full-height">
      <div class="row items-center justify-between q-pa-md border-bottom bg-panel shrink-0">
        <div class="row items-center op-gap-8 no-wrap" style="min-width: 0;">
          <q-btn flat dense round icon="close" color="grey-5" aria-label="Close KPI details" @click="close" />
          <div style="min-width: 0;">
            <div class="text-weight-bold ellipsis" style="font-size: 15px;">{{ payload?.label || 'KPI DETAILS' }}</div>
            <div class="text-caption text-muted ellipsis">{{ payload?.description || 'Underlying records for this metric' }}</div>
          </div>
        </div>
        <div class="row items-center op-gap-8 shrink-0">
          <q-badge color="teal-9" text-color="teal-2" class="text-weight-bold">
            {{ Number(payload?.total ?? 0).toLocaleString() }}
          </q-badge>
          <q-btn flat dense round icon="refresh" color="teal-3" :loading="loading" aria-label="Refresh KPI details" @click="reload" />
        </div>
      </div>

      <div class="row items-center q-pa-md q-gutter-sm border-bottom bg-panel shrink-0">
        <q-input
          v-model="search"
          dense
          outlined
          clearable
          debounce="350"
          placeholder="Search records…"
          class="col"
          aria-label="Search KPI records"
          @update:model-value="onSearch"
        >
          <template #prepend>
            <q-icon name="search" />
          </template>
        </q-input>
        <q-btn
          v-if="payload?.moduleTab"
          dense
          outline
          color="teal-3"
          no-caps
          icon="open_in_new"
          label="Open module"
          class="shrink-0"
          @click="openModule"
        />
      </div>

      <div v-if="loading && !payload" class="col flex flex-center">
        <q-spinner color="teal-3" size="2.5em" />
      </div>

      <div v-else-if="error" class="col column flex-center q-pa-lg text-center op-gap-8">
        <q-icon name="error_outline" color="red-4" size="2rem" />
        <div class="text-caption text-red-3">{{ error }}</div>
        <q-btn dense outline color="teal-3" label="Retry" no-caps @click="reload" />
      </div>

      <div v-else class="col column" style="min-height: 0;">
        <div v-if="payload?.notes" class="q-px-md q-pt-sm">
          <q-banner dense class="bg-panel border-muted rounded-borders text-caption text-muted">
            {{ payload.notes }}
          </q-banner>
        </div>

        <div class="col q-pa-md" style="min-height: 0; overflow: auto;">
          <q-table
            flat
            bordered
            dense
            class="bg-panel text-main kpi-detail-table"
            :rows="payload?.rows || []"
            :columns="tableColumns"
            row-key="__rowKey"
            :loading="loading"
            :pagination="pagination"
            :rows-per-page-options="[10, 25, 50]"
            binary-state-sort
            no-data-label="No records match this KPI for your institution."
            @request="onTableRequest"
          >
            <template #body-cell-actions="props">
              <q-td :props="props">
                <q-btn
                  v-if="rowAction(props.row)"
                  flat
                  dense
                  no-caps
                  color="teal-3"
                  size="sm"
                  :label="rowAction(props.row).label"
                  @click="emitRowAction(props.row)"
                />
                <span v-else class="text-caption text-muted">—</span>
              </q-td>
            </template>
          </q-table>
        </div>

        <div class="q-px-md q-pb-md text-caption text-muted shrink-0">
          Source: {{ payload?.dataSource || '—' }}
          <span class="q-mx-xs">·</span>
          Page {{ payload?.page || 1 }} of {{ totalPages }}
        </div>
      </div>
    </div>
  </q-drawer>
</template>

<script setup>
import { computed, ref, watch } from 'vue'
import axios from 'axios'
import { useQuasar } from 'quasar'

const emit = defineEmits(['open-module', 'row-action'])

const $q = useQuasar()
const isOpen = ref(false)
const loading = ref(false)
const error = ref('')
const payload = ref(null)
const activeKpiKey = ref('')
const expectedTotal = ref(null)
const search = ref('')
const pagination = ref({
  page: 1,
  rowsPerPage: 25,
  rowsNumber: 0,
})

const drawerWidth = computed(() => ($q.screen.lt.md ? Math.max($q.screen.width - 8, 320) : 760))

const totalPages = computed(() => {
  const total = Number(payload.value?.total || 0)
  const size = Number(payload.value?.pageSize || pagination.value.rowsPerPage || 25)
  return Math.max(1, Math.ceil(total / size))
})

const tableColumns = computed(() => {
  const cols = (payload.value?.columns || []).map((c) => ({
    name: c.name,
    label: c.label,
    field: c.field,
    align: c.align || 'left',
    sortable: true,
    format: (val) => formatCell(c.field, val),
  }))
  cols.push({
    name: 'actions',
    label: 'Action',
    field: 'actions',
    align: 'right',
  })
  return cols
})

function authHeaders() {
  const token = localStorage.getItem('invify_agent_token')
  return token ? { Authorization: `Bearer ${token}` } : {}
}

function formatCell(field, val) {
  if (val == null || val === '') return '—'
  if (Array.isArray(val)) return val.length ? val.join(', ') : '—'
  if (typeof val === 'number' && /amount|Amount/.test(field)) {
    return `₦${val.toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
  }
  if (typeof val === 'string' && /^\d{4}-\d{2}-\d{2}/.test(val)) {
    const d = new Date(val)
    if (!Number.isNaN(d.getTime())) return d.toLocaleString()
  }
  return String(val)
}

function withRowKeys(data) {
  if (!data) return data
  const rows = (data.rows || []).map((row, idx) => ({
    ...row,
    __rowKey:
      row.enrolmentId ||
      row.recordId ||
      row.batchId ||
      row.providerId ||
      row.taskReference ||
      row.memberId ||
      `${data.kpiKey}-${data.page}-${idx}`,
  }))
  return { ...data, rows }
}

async function reload() {
  if (!activeKpiKey.value) return
  loading.value = true
  error.value = ''
  try {
    const res = await axios.get('/api/agent/hmo/kpi-details', {
      headers: authHeaders(),
      params: {
        kpiKey: activeKpiKey.value,
        page: pagination.value.page,
        pageSize: pagination.value.rowsPerPage,
        search: search.value || undefined,
      },
    })
    payload.value = withRowKeys(res.data?.data || null)
    if (!payload.value) {
      error.value = 'No KPI detail payload returned'
    } else {
      pagination.value.rowsNumber = Number(payload.value.total || 0)
      if (
        expectedTotal.value != null &&
        Number(payload.value.total) !== Number(expectedTotal.value) &&
        !search.value
      ) {
        $q.notify({
          type: 'warning',
          message: `Detail count (${payload.value.total}) differs from dashboard KPI (${expectedTotal.value}). Showing authoritative detail query.`,
          timeout: 4500,
        })
      }
    }
  } catch (err) {
    error.value = err.response?.data?.message || err.message || 'Failed to load KPI details'
    payload.value = null
  } finally {
    loading.value = false
  }
}

function onSearch() {
  pagination.value.page = 1
  reload()
}

function onTableRequest(req) {
  pagination.value.page = req.pagination.page
  pagination.value.rowsPerPage = req.pagination.rowsPerPage
  reload()
}

function openModule() {
  if (!payload.value?.moduleTab) return
  emit('open-module', payload.value.moduleTab)
  close()
}

function rowAction(row) {
  if (row.enrolmentId) return { label: 'View enrollment', type: 'enrollment', id: row.enrolmentId }
  if (row.batchId) return { label: 'Open batch', type: 'batch', id: row.batchId }
  if (row.recordId) return { label: 'Open claim', type: 'claim', id: row.recordId }
  if (row.tenantId) return { label: 'View school', type: 'school', id: row.tenantId }
  if (row.providerId) return { label: 'View provider', type: 'provider', id: row.providerId }
  if (row.taskReference) return { label: 'Open task', type: 'task', id: row.taskReference }
  return null
}

function emitRowAction(row) {
  const action = rowAction(row)
  if (!action) return
  emit('row-action', { ...action, row })
}

async function open(kpiKey, options = {}) {
  activeKpiKey.value = String(kpiKey || '').trim()
  if (!activeKpiKey.value) {
    $q.notify({ type: 'warning', message: 'KPI key is missing' })
    return
  }
  expectedTotal.value = options.expectedTotal != null ? Number(options.expectedTotal) : null
  search.value = ''
  pagination.value = { page: 1, rowsPerPage: 25, rowsNumber: 0 }
  payload.value = null
  error.value = ''
  isOpen.value = true
  await reload()
}

function close() {
  isOpen.value = false
}

watch(
  () => $q.screen.lt.md,
  () => {
    // width is computed; force re-render of drawer sizing on breakpoint change
  },
)

defineExpose({ open, close })
</script>

<style scoped>
.border-muted { border: 1px solid var(--op-border, #2a3339); }
.border-bottom { border-bottom: 1px solid var(--op-border, #1a2024); }
.border-left { border-left: 1px solid var(--op-border, #1a2024); }
.op-gap-8 { gap: 8px; }
.kpi-detail-table :deep(thead tr),
.kpi-detail-table :deep(tbody td) {
  background: transparent;
}
.kpi-detail-drawer :deep(.q-drawer__content) {
  height: 100%;
}
</style>
