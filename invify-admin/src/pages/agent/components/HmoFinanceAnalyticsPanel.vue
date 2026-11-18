<template>
  <div class="hmo-finance column op-gap-16">
    <div class="finance-banner row items-center op-gap-8 q-pa-sm">
      <q-icon name="privacy_tip" color="amber-8" />
      <div class="text-caption">
        Fee orchestration is in <strong>SHADOW</strong> mode. Assessed institute share and pending payables are accounting balances, not withdrawable cash. Payouts remain disabled.
      </div>
    </div>

    <div class="row q-col-gutter-md">
      <div v-for="card in kpiCards" :key="card.key" class="col-12 col-sm-6 col-md-4 col-lg-2">
        <button
          type="button"
          class="finance-kpi full-width text-left"
          :class="{ 'is-shadow': card.shadow, 'is-clickable': card.target }"
          @click="onKpiClick(card)"
        >
          <div class="row items-start justify-between no-wrap">
            <div class="text-caption text-muted">{{ card.label }}</div>
            <q-icon :name="card.icon" :class="card.iconClass" size="20px" />
          </div>
          <div class="text-h6 text-weight-bolder q-mt-xs" :class="card.valueClass">{{ card.display }}</div>
          <div class="text-caption text-muted q-mt-xs">{{ card.hint }}</div>
          <div v-if="card.trend" class="text-caption q-mt-xs" :class="trendClass(card.trend)">{{ card.trend.label }}</div>
          <q-tooltip anchor="top middle" self="bottom middle">{{ card.tooltip }}</q-tooltip>
        </button>
      </div>
    </div>

    <q-linear-progress v-if="loading" color="teal-6" indeterminate class="q-mb-sm" />
    <div class="finance-toolbar row items-center q-col-gutter-sm">
      <div class="col-12 col-md-auto text-caption text-muted text-weight-bold">ANALYTICS PERIOD</div>
      <div class="col-12 col-md">
        <q-btn-toggle
          v-model="range"
          unelevated
          dense
          no-caps
          toggle-color="teal-8"
          :options="rangeOptions"
          @update:model-value="reloadAnalytics"
        />
      </div>
      <div v-if="range === 'custom'" class="col-12 col-md-5 row op-gap-8">
        <q-input v-model="customFrom" dense outlined type="date" label="From" class="col" :dark="isDark" @update:model-value="reloadAnalytics" />
        <q-input v-model="customTo" dense outlined type="date" label="To" class="col" :dark="isDark" @update:model-value="reloadAnalytics" />
      </div>
      <div class="col-12 col-md-auto text-caption text-muted">
        Balances are current. Charts and tables follow this period.
      </div>
    </div>

    <div class="row q-col-gutter-md">
      <div class="col-12 col-lg-8">
        <div class="finance-card">
          <div class="finance-card__title">Institute fee share trend</div>
          <div v-if="!hasTrendData" class="finance-empty">
            <q-icon name="show_chart" size="32px" />
            <div>No assessed fee history in this period.</div>
            <div class="text-caption text-muted">Shares appear after linked tenants transact. No sample revenue is shown.</div>
          </div>
          <apexchart v-else type="area" height="280" :options="trendChartOptions" :series="trendSeries" />
        </div>
      </div>
      <div class="col-12 col-lg-4">
        <div class="finance-card">
          <div class="finance-card__title">Fee distribution</div>
          <div v-if="!feeDistribution.length" class="finance-empty">
            <q-icon name="donut_large" size="32px" />
            <div>No fee categories recorded yet.</div>
          </div>
          <template v-else>
            <apexchart type="donut" height="220" :options="donutOptions" :series="donutSeries" />
            <div v-for="slice in feeDistribution" :key="slice.category" class="row justify-between text-caption q-mt-xs">
              <span>{{ slice.category }} · {{ slice.txn_count }} txn</span>
              <span>{{ formatKobo(slice.assessed_kobo) }} ({{ slice.percent }}%)</span>
            </div>
          </template>
        </div>
      </div>
    </div>

    <div class="row q-col-gutter-md">
      <div class="col-12 col-lg-7">
        <div class="finance-card">
          <div class="finance-card__title">Transaction volume and fee assessment</div>
          <div v-if="!hasVolumeData" class="finance-empty">
            <q-icon name="stacked_bar_chart" size="32px" />
            <div>No transaction volume in this period.</div>
          </div>
          <apexchart v-else type="line" height="280" :options="volumeChartOptions" :series="volumeSeries" />
          <div v-if="hasVolumeData && !principalAvailable" class="text-caption text-muted q-mt-sm">
            Gross transaction value is unavailable for these assessments. Volume uses transaction count and assessed share only.
          </div>
        </div>
      </div>
      <div class="col-12 col-lg-5">
        <div class="finance-card">
          <div class="finance-card__title">Payable and earnings status</div>
          <div v-if="!statusBuckets.length" class="finance-empty">
            <q-icon name="account_balance" size="32px" />
            <div>No ledger status totals to chart.</div>
          </div>
          <apexchart v-else type="bar" height="280" :options="statusChartOptions" :series="statusSeries" />
        </div>
      </div>
    </div>

    <div class="finance-card">
      <div class="finance-card__title">Institution earnings breakdown</div>
      <div v-if="!topInstitutions.length" class="finance-empty">
        <q-icon name="apartment" size="32px" />
        <div>No participating schools or employers in this period.</div>
      </div>
      <apexchart v-else type="bar" height="280" :options="institutionChartOptions" :series="institutionSeries" />
    </div>

    <div class="row q-col-gutter-md">
      <div class="col-12 col-lg-8">
        <div class="finance-card">
          <div class="row items-center justify-between q-mb-sm">
            <div class="finance-card__title q-mb-none">Recent institute fee shares</div>
            <q-badge outline color="grey-6">{{ feeShares.total || 0 }} records</q-badge>
          </div>
          <div class="row q-col-gutter-sm q-mb-sm">
            <div class="col-12 col-md-5">
              <q-input v-model="shareSearch" dense outlined debounce="300" placeholder="Search reference, institution…" :dark="isDark" @update:model-value="reloadAnalytics">
                <template #prepend><q-icon name="search" /></template>
              </q-input>
            </div>
            <div class="col-12 col-md-3">
              <q-select v-model="shareStatus" dense outlined emit-value map-options :options="shareStatusOptions" :dark="isDark" @update:model-value="reloadAnalytics" />
            </div>
          </div>
          <div v-if="!(feeShares.rows || []).length" class="finance-empty">
            No institute fee shares recorded yet. Shares appear after tenants transact.
          </div>
          <div v-else class="table-wrap">
            <table class="finance-table">
              <thead>
                <tr>
                  <th>Reference</th>
                  <th>Transaction</th>
                  <th>Institution</th>
                  <th>Date</th>
                  <th>Gross</th>
                  <th>Assessed share</th>
                  <th>Status</th>
                  <th></th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="row in feeShares.rows" :key="row.assessment_id || row.reference">
                  <td class="mono">{{ shortRef(row.reference || row.assessment_id) }}</td>
                  <td class="mono">{{ row.transaction_reference || '—' }}</td>
                  <td>{{ row.institution || row.institution_name || row.tenant_id || '—' }}</td>
                  <td>{{ formatDate(row.transaction_date || row.date) }}</td>
                  <td>{{ row.gross_amount_available ? formatKobo(row.transaction_amount_kobo) : 'Unavailable' }}</td>
                  <td class="text-weight-bold">{{ formatKobo(row.assessed_institute_share_kobo || row.agent_share_kobo) }}</td>
                  <td><q-badge :color="row.fee_status === 'ASSESSED' ? 'teal-8' : 'amber-9'" :text-color="row.fee_status === 'ASSESSED' ? 'white' : 'amber-2'">{{ row.fee_status || row.status || 'PENDING' }}</q-badge></td>
                  <td>
                    <q-btn flat dense no-caps size="sm" color="teal-4" label="Details" @click="openShare(row)" />
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
          <div class="row justify-end q-mt-sm" v-if="feeShares.pages > 1">
            <q-pagination v-model="sharePage" :max="feeShares.pages" max-pages="7" direction-links @update:model-value="reloadAnalytics" />
          </div>
        </div>
      </div>

      <div class="col-12 col-lg-4">
        <div class="wallet-panel column op-gap-12">
          <div class="row items-center justify-between">
            <div class="finance-card__title q-mb-none">Wallet Center</div>
            <q-badge color="blue-grey-8" text-color="grey-3">Read-only</q-badge>
          </div>
          <div class="wallet-row">
            <div>
              <div class="text-caption text-muted">Legacy wallet balance</div>
              <div class="text-h6 text-weight-bold text-positive">{{ formatMoney(wallet.summary?.availableBalance) }}</div>
            </div>
            <q-badge outline color="green-6">Spendable wallet</q-badge>
          </div>
          <div class="wallet-row">
            <div>
              <div class="text-caption text-muted">Assessed institute share</div>
              <div class="text-h6 text-weight-bold text-amber-8">{{ formatKobo(fee.assessed_kobo) }}</div>
            </div>
            <q-badge outline color="amber-8">Accounting</q-badge>
          </div>
          <div class="wallet-row">
            <div>
              <div class="text-caption text-muted">Pending payable</div>
              <div class="text-h6 text-weight-bold">{{ formatKobo(fee.pending_payable_kobo) }}</div>
            </div>
            <q-badge outline color="amber-8">Not cash</q-badge>
          </div>
          <div class="wallet-row">
            <div>
              <div class="text-caption text-muted">Available balance</div>
              <div class="text-h6 text-weight-bold text-muted">{{ formatKobo(fee.available_kobo) }}</div>
            </div>
            <q-badge color="grey-8">{{ fee.labels?.available || 'NOT YET AVAILABLE' }}</q-badge>
          </div>
          <q-btn color="amber-8" text-color="black" icon="open_in_new" :label="isHmo ? 'HMO earnings ledger' : 'Open Wallet Center'" class="full-width" no-caps @click="openWallet" />
          <q-btn v-if="isHmo" outline color="teal-6" icon="health_and_safety" label="HMO Earnings" class="full-width" no-caps @click="$router.push('/institute/finance/hmo-earnings')" />
          <q-btn v-if="isHmo" outline color="teal-6" icon="outbox" label="Withdrawals" class="full-width" no-caps @click="$router.push('/institute/finance/withdrawals')" />
          <q-btn v-if="isHmo" outline color="grey-6" icon="account_balance" label="Bank Accounts" class="full-width" no-caps @click="$router.push('/institute/settings/bank-accounts')" />
          <q-btn outline color="grey-6" icon="receipt_long" label="Wallet Transactions" class="full-width" no-caps @click="openWallet" />
        </div>
      </div>
    </div>

    <div class="finance-card">
      <div class="row items-center justify-between q-mb-sm">
        <div class="finance-card__title q-mb-none">Recent withdrawals</div>
        <q-badge outline color="grey-6">{{ withdrawals.total || 0 }} records</q-badge>
      </div>
      <div class="row q-col-gutter-sm q-mb-sm">
        <div class="col-12 col-md-4">
          <q-input v-model="withdrawalSearch" dense outlined debounce="300" placeholder="Search withdrawal reference…" :dark="isDark" @update:model-value="reloadAnalytics">
            <template #prepend><q-icon name="search" /></template>
          </q-input>
        </div>
        <div class="col-12 col-md-3">
          <q-select v-model="withdrawalStatus" dense outlined emit-value map-options :options="withdrawalStatusOptions" :dark="isDark" @update:model-value="reloadAnalytics" />
        </div>
      </div>
      <div v-if="!(withdrawals.rows || []).length" class="finance-empty">No recent withdrawals.</div>
      <div v-else class="table-wrap">
        <table class="finance-table">
          <thead>
            <tr>
              <th>Withdrawal reference</th>
              <th>Amount</th>
              <th>Bank account</th>
              <th>Request date</th>
              <th>Approval</th>
              <th>Settlement</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="row in withdrawals.rows" :key="row.id || row.reference">
              <td class="mono">{{ shortRef(row.withdrawal_reference || row.reference || row.id) }}</td>
              <td class="text-weight-bold">{{ formatKobo(row.amount_kobo) }}</td>
              <td>{{ row.bank_account || 'Unavailable' }}</td>
              <td>{{ formatDate(row.request_date || row.created_at) }}</td>
              <td><q-badge color="blue-grey-8">{{ row.approval_status || row.status || '—' }}</q-badge></td>
              <td><q-badge :color="row.settlement_status === 'SETTLED' ? 'green-8' : 'grey-8'">{{ row.settlement_status || 'UNSETTLED' }}</q-badge></td>
              <td><q-btn flat dense no-caps size="sm" color="teal-4" label="Details" @click="openWithdrawal(row)" /></td>
            </tr>
          </tbody>
        </table>
      </div>
      <div class="row justify-end q-mt-sm" v-if="withdrawals.pages > 1">
        <q-pagination v-model="withdrawalPage" :max="withdrawals.pages" max-pages="7" direction-links @update:model-value="reloadAnalytics" />
      </div>
    </div>

    <q-dialog v-model="detailOpen">
      <q-card class="finance-dialog" style="min-width: 360px; max-width: 560px">
        <q-card-section class="row items-center">
          <div class="text-h6">{{ detailTitle }}</div>
          <q-space />
          <q-btn icon="close" flat round dense v-close-popup />
        </q-card-section>
        <q-card-section class="column op-gap-8 text-caption">
          <div v-for="item in detailRows" :key="item.label" class="row justify-between">
            <span class="text-muted">{{ item.label }}</span>
            <span class="text-weight-medium">{{ item.value }}</span>
          </div>
        </q-card-section>
      </q-card>
    </q-dialog>
  </div>
</template>

<script setup>
import { computed, onMounted, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { useQuasar } from 'quasar'
import axios from 'axios'
import VueApexCharts from 'vue3-apexcharts'

const props = defineProps({
  payload: { type: Object, default: () => ({}) },
  identity: { type: Object, default: () => ({}) },
  authHeaders: { type: Object, default: () => ({}) },
})

const $q = useQuasar()
const router = useRouter()
const apexchart = VueApexCharts
const isDark = computed(() => $q.dark.isActive)
const isHmo = computed(() => String(props.identity?.institutionType || '').toUpperCase() === 'HMO')

const range = ref('30d')
const customFrom = ref('')
const customTo = ref('')
const shareSearch = ref('')
const shareStatus = ref('ALL')
const sharePage = ref(1)
const withdrawalSearch = ref('')
const withdrawalStatus = ref('ALL')
const withdrawalPage = ref(1)
const analytics = ref(null)
const loading = ref(false)
const detailOpen = ref(false)
const detailTitle = ref('')
const detailRows = ref([])

const rangeOptions = [
  { label: '7 days', value: '7d' },
  { label: '30 days', value: '30d' },
  { label: '90 days', value: '90d' },
  { label: '12 months', value: '12m' },
  { label: 'Custom', value: 'custom' },
]
const shareStatusOptions = [
  { label: 'All statuses', value: 'ALL' },
  { label: 'Pending', value: 'PENDING' },
  { label: 'Assessed', value: 'ASSESSED' },
]
const withdrawalStatusOptions = [
  { label: 'All statuses', value: 'ALL' },
  { label: 'Pending', value: 'PENDING' },
  { label: 'Requested', value: 'REQUESTED' },
  { label: 'Approved', value: 'APPROVED' },
  { label: 'Settled', value: 'SETTLED' },
  { label: 'Rejected', value: 'REJECTED' },
]

const fee = computed(() => props.payload?.feeOrchestration || {})
const wallet = computed(() => analytics.value?.wallet || props.payload?.wallet || { summary: {} })
const charts = computed(() => analytics.value?.charts || fee.value.charts || {})
const feeShares = computed(() => analytics.value?.fee_shares || {
  rows: fee.value.recent || [],
  total: (fee.value.recent || []).length,
  pages: 1,
})
const withdrawals = computed(() => analytics.value?.withdrawals || {
  rows: (props.payload?.wallet?.recentWithdrawals || fee.value.recent_withdrawals || []).map((w) => ({
    ...w,
    amount_kobo: w.amount_kobo != null ? w.amount_kobo : Math.round(Number(w.amount || 0) * 100),
  })),
  total: (props.payload?.wallet?.recentWithdrawals || []).length,
  pages: 1,
})

function formatMoney(num) {
  return `₦${Number(num || 0).toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
}
function formatKobo(kobo) {
  if (kobo === null || kobo === undefined) return 'Unavailable'
  return formatMoney(Number(kobo || 0) / 100)
}
function formatDate(value) {
  if (!value) return '—'
  const d = new Date(value)
  return Number.isNaN(d.getTime()) ? '—' : d.toLocaleDateString()
}
function shortRef(value) {
  const s = String(value || '')
  return s.length > 12 ? `${s.slice(0, 8)}…` : s || '—'
}
function trendClass(trend) {
  if (trend?.direction === 'up') return 'text-positive'
  if (trend?.direction === 'down') return 'text-negative'
  return 'text-muted'
}

const kpiCards = computed(() => {
  const snap = fee.value
  const trends = analytics.value?.trends || snap.kpis || {}
  const count = analytics.value?.kpis?.assessment_count ?? snap.assessment_count ?? 0
  return [
    {
      key: 'assessed',
      label: 'Total assessed institute share',
      display: formatKobo(snap.assessed_kobo),
      hint: 'Accounting balance',
      icon: 'payments',
      iconClass: 'text-amber-8',
      valueClass: 'text-amber-8',
      shadow: true,
      target: 'shares',
      trend: trends.assessed_kobo?.trend || null,
      tooltip: 'Sum of AGENT_FEE lines on owned-tenant fee assessments. Shadow mode: not withdrawable cash.',
    },
    {
      key: 'payable',
      label: 'Pending payable',
      display: formatKobo(snap.pending_payable_kobo),
      hint: 'Assessed, not released',
      icon: 'hourglass_top',
      iconClass: 'text-orange-8',
      valueClass: '',
      shadow: true,
      target: 'shares',
      trend: trends.pending_payable_kobo?.trend || null,
      tooltip: 'In SHADOW mode this equals assessed institute share. It is a payable, not available cash.',
    },
    {
      key: 'pending_earnings',
      label: 'Pending earnings',
      display: formatMoney(wallet.value.summary?.pendingBalance || wallet.value.summary?.pendingEarnings),
      hint: 'Legacy wallet pending',
      icon: 'pending_actions',
      iconClass: 'text-amber-8',
      valueClass: 'text-amber-8',
      target: 'wallet',
      trend: null,
      tooltip: 'Pending balance from the existing agent wallet. Separate from fee-orchestration payables.',
    },
    {
      key: 'not_available',
      label: 'Not yet available',
      display: formatKobo(snap.available_kobo),
      hint: snap.labels?.available || 'NOT YET AVAILABLE',
      icon: 'lock',
      iconClass: 'text-grey-6',
      valueClass: 'text-muted',
      shadow: true,
      tooltip: 'Fee-orchestration available cash. Remains ₦0.00 while FEE_ORCHESTRATION_LIVE is false.',
    },
    {
      key: 'legacy',
      label: 'Legacy wallet available',
      display: formatMoney(wallet.value.summary?.availableBalance),
      hint: 'Existing wallet, not fee share',
      icon: 'account_balance_wallet',
      iconClass: 'text-positive',
      valueClass: 'text-positive',
      target: 'wallet',
      tooltip: 'Spendable balance from agent_wallets. This is not assessed institute fee share.',
    },
    {
      key: 'txns',
      label: 'Total fee transactions',
      display: Number(count || 0).toLocaleString(),
      hint: analytics.value ? 'In selected period' : 'Loaded assessments',
      icon: 'receipt_long',
      iconClass: 'text-teal-6',
      valueClass: '',
      target: 'shares',
      trend: trends.assessment_count?.trend || null,
      tooltip: 'Count of owned-tenant fee assessments in the current read model window.',
    },
  ]
})

const trendDays = computed(() => charts.value.commission_by_day || [])
const hasTrendData = computed(() => trendDays.value.some((d) => Number(d.assessed_kobo || 0) !== 0 || Number(d.pending_payable_kobo || 0) !== 0 || Number(d.pending_earnings_kobo || 0) !== 0))
const volumeDays = computed(() => charts.value.volume_by_day || [])
const hasVolumeData = computed(() => volumeDays.value.some((d) => Number(d.txn_count || 0) > 0 || Number(d.assessed_kobo || 0) > 0))
const principalAvailable = computed(() => volumeDays.value.some((d) => d.principal_available))
const feeDistribution = computed(() => charts.value.fee_distribution || [])
const topInstitutions = computed(() => charts.value.top_tenants_by_commission || [])
const statusBuckets = computed(() => (charts.value.status_buckets || []).filter((b) => b.key !== 'available' || b.eligible || Number(b.kobo || 0) === 0))

const chartTheme = computed(() => ({
  chart: { toolbar: { show: false }, background: 'transparent', animations: { enabled: true, speed: 400 } },
  theme: { mode: isDark.value ? 'dark' : 'light' },
  legend: { labels: { colors: isDark.value ? '#cbd5e1' : '#334155' } },
  grid: { borderColor: isDark.value ? '#1f2a33' : '#e2e8f0' },
  dataLabels: { enabled: false },
  tooltip: { theme: isDark.value ? 'dark' : 'light' },
  xaxis: { labels: { style: { colors: isDark.value ? '#94a3b8' : '#64748b' } } },
  yaxis: { labels: { style: { colors: isDark.value ? '#94a3b8' : '#64748b' } } },
}))

const trendSeries = computed(() => {
  const series = [
    { name: 'Assessed share', data: trendDays.value.map((d) => Number(d.assessed_kobo || 0) / 100) },
    { name: 'Pending payable', data: trendDays.value.map((d) => Number(d.pending_payable_kobo || 0) / 100) },
  ]
  if (trendDays.value.some((d) => Number(d.pending_earnings_kobo || 0) > 0)) {
    series.push({ name: 'Pending earnings', data: trendDays.value.map((d) => Number(d.pending_earnings_kobo || 0) / 100) })
  }
  return series
})
const trendChartOptions = computed(() => ({
  ...chartTheme.value,
  chart: { ...chartTheme.value.chart, type: 'area' },
  stroke: { curve: 'smooth', width: 2 },
  colors: ['#14b8a6', '#f59e0b', '#64748b'],
  fill: { type: 'gradient', gradient: { shadeIntensity: 1, opacityFrom: 0.35, opacityTo: 0.02, stops: [0, 100] } },
  xaxis: { ...chartTheme.value.xaxis, categories: trendDays.value.map((d) => d.day) },
  yaxis: { ...chartTheme.value.yaxis, labels: { ...chartTheme.value.yaxis.labels, formatter: (v) => `₦${Number(v || 0).toLocaleString()}` } },
}))

const volumeSeries = computed(() => {
  const series = [
    { name: 'Transactions', type: 'column', data: volumeDays.value.map((d) => Number(d.txn_count || 0)) },
    { name: 'Assessed share (₦)', type: 'line', data: volumeDays.value.map((d) => Number(d.assessed_kobo || 0) / 100) },
  ]
  if (principalAvailable.value) {
    series.splice(1, 0, { name: 'Transaction value (₦)', type: 'line', data: volumeDays.value.map((d) => Number(d.principal_kobo || 0) / 100) })
  }
  return series
})
const volumeChartOptions = computed(() => ({
  ...chartTheme.value,
  stroke: { width: [0, 3, 3] },
  colors: ['#0f766e', '#f8c11a', '#38bdf8'],
  plotOptions: { bar: { columnWidth: '45%', borderRadius: 4 } },
  xaxis: { ...chartTheme.value.xaxis, categories: volumeDays.value.map((d) => d.day) },
}))

const donutSeries = computed(() => feeDistribution.value.map((s) => Number(s.assessed_kobo || 0) / 100))
const donutOptions = computed(() => ({
  ...chartTheme.value,
  labels: feeDistribution.value.map((s) => s.category),
  colors: ['#14b8a6', '#f59e0b', '#38bdf8', '#a78bfa', '#f43f5e', '#94a3b8'],
  legend: { ...chartTheme.value.legend, position: 'bottom' },
}))

const institutionSeries = computed(() => [{
  name: 'Assessed share',
  data: topInstitutions.value.map((t) => Number(t.assessed_kobo || 0) / 100),
}])
const institutionChartOptions = computed(() => ({
  ...chartTheme.value,
  chart: { ...chartTheme.value.chart, type: 'bar' },
  plotOptions: { bar: { horizontal: true, borderRadius: 4, barHeight: '60%' } },
  colors: ['#14b8a6'],
  xaxis: { ...chartTheme.value.xaxis, categories: topInstitutions.value.map((t) => t.institution_name || t.tenant_id) },
  tooltip: {
    ...chartTheme.value.tooltip,
    y: { formatter: (v, opts) => {
      const row = topInstitutions.value[opts.dataPointIndex] || {}
      return `${formatMoney(v)} · ${row.txn_count || 0} txn · pending ${formatKobo(row.pending_payable_kobo)}`
    } },
  },
}))

const statusSeries = computed(() => [{
  name: 'Amount (₦)',
  data: statusBuckets.value.map((b) => Number(b.kobo || 0) / 100),
}])
const statusChartOptions = computed(() => ({
  ...chartTheme.value,
  plotOptions: { bar: { borderRadius: 4, distributed: true } },
  colors: statusBuckets.value.map((b) => (b.key === 'available' && !b.eligible ? '#64748b' : '#14b8a6')),
  xaxis: { ...chartTheme.value.xaxis, categories: statusBuckets.value.map((b) => b.label) },
  legend: { show: false },
}))

function onKpiClick(card) {
  if (card.target === 'wallet') {
    document.querySelector('.wallet-panel')?.scrollIntoView({ behavior: 'smooth', block: 'center' })
    return
  }
  if (card.target === 'shares') {
    document.querySelector('.finance-table')?.scrollIntoView({ behavior: 'smooth', block: 'start' })
  }
}

function openWallet() {
  router.push(isHmo.value ? '/institute/finance/hmo-earnings' : '/institute/wallet')
}

function openShare(row) {
  detailTitle.value = 'Institute fee share'
  detailRows.value = [
    { label: 'Reference', value: row.reference || row.assessment_id || '—' },
    { label: 'Transaction', value: row.transaction_reference || '—' },
    { label: 'Institution', value: row.institution || row.tenant_id || '—' },
    { label: 'Date', value: formatDate(row.transaction_date || row.date) },
    { label: 'Gross amount', value: row.gross_amount_available ? formatKobo(row.transaction_amount_kobo) : 'Unavailable' },
    { label: 'Assessed share', value: formatKobo(row.assessed_institute_share_kobo || row.agent_share_kobo) },
    { label: 'Fee status', value: row.fee_status || row.status || 'PENDING' },
    { label: 'Mode', value: row.mode || 'SHADOW' },
  ]
  detailOpen.value = true
}

function openWithdrawal(row) {
  detailTitle.value = 'Withdrawal'
  detailRows.value = [
    { label: 'Reference', value: row.withdrawal_reference || row.reference || row.id || '—' },
    { label: 'Amount', value: formatKobo(row.amount_kobo) },
    { label: 'Bank account', value: row.bank_account || 'Unavailable' },
    { label: 'Requested', value: formatDate(row.request_date || row.created_at) },
    { label: 'Approval', value: row.approval_status || row.status || '—' },
    { label: 'Settlement', value: row.settlement_status || 'UNSETTLED' },
  ]
  detailOpen.value = true
}

async function reloadAnalytics() {
  loading.value = true
  try {
    const params = {
      range: range.value,
      share_search: shareSearch.value || undefined,
      share_status: shareStatus.value,
      share_page: sharePage.value,
      withdrawal_search: withdrawalSearch.value || undefined,
      withdrawal_status: withdrawalStatus.value,
      withdrawal_page: withdrawalPage.value,
      page_size: 10,
    }
    if (range.value === 'custom') {
      if (customFrom.value) params.from = new Date(customFrom.value).toISOString()
      if (customTo.value) params.to = new Date(`${customTo.value}T23:59:59.000Z`).toISOString()
    }
    const { data } = await axios.get('/api/agent/finance-analytics', { headers: props.authHeaders, params })
    analytics.value = data
  } catch (err) {
    $q.notify({
      type: 'negative',
      message: err?.response?.data?.message || 'Could not load finance analytics. Showing dashboard snapshot.',
    })
  } finally {
    loading.value = false
  }
}

watch(() => props.payload?.feeOrchestration, () => {
  if (!analytics.value) analytics.value = null
})

onMounted(() => {
  reloadAnalytics()
})
</script>

<style scoped>
.hmo-finance {
  color: var(--institute-text, #f8f9fa);
}
.finance-banner {
  background: linear-gradient(90deg, rgba(245, 158, 11, 0.12), rgba(15, 23, 42, 0.04));
  border: 1px solid rgba(245, 158, 11, 0.35);
  border-radius: 12px;
  color: #fbbf24;
}
.finance-kpi, .finance-card, .wallet-panel, .finance-dialog {
  background: var(--institute-panel-bg, #12181c);
  border: 1px solid var(--institute-border, #2a3339);
  border-radius: 14px;
}
.finance-kpi {
  padding: 14px;
  min-height: 132px;
  cursor: default;
}
.finance-kpi.is-clickable { cursor: pointer; }
.finance-kpi.is-shadow { box-shadow: inset 3px 0 0 #f59e0b; }
.finance-card, .wallet-panel { padding: 16px; }
.finance-card__title {
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 0.04em;
  text-transform: uppercase;
  color: var(--institute-muted, #868e96);
  margin-bottom: 12px;
}
.finance-empty {
  min-height: 180px;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 6px;
  color: var(--institute-muted, #868e96);
  text-align: center;
  padding: 24px;
}
.wallet-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
  padding: 10px 0;
  border-bottom: 1px solid var(--institute-border, #2a3339);
}
.table-wrap { overflow: auto; }
.finance-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 12px;
}
.finance-table th {
  text-align: left;
  color: var(--institute-muted, #868e96);
  font-size: 10px;
  letter-spacing: 0.04em;
  text-transform: uppercase;
  padding: 8px;
  border-bottom: 1px solid var(--institute-border, #2a3339);
}
.finance-table td { padding: 8px; border-bottom: 1px solid var(--institute-border, #1a2024); }
.mono { font-family: 'JetBrains Mono', ui-monospace, monospace; font-size: 11px; }
:global(body.institute-theme-light) .finance-banner { color: #92400e; background: #fffbeb; }
:global(body.institute-theme-light) .hmo-finance { color: #0f172a; }
</style>
