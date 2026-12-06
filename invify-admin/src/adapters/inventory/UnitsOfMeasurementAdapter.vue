<template>
  <div class="uom-adapter q-pa-md">
    <div class="row items-center justify-between q-mb-md">
      <div>
        <div class="text-caption text-grey-7">Inventory Settings</div>
        <h5 class="q-ma-none text-weight-bold">Units of Measurement</h5>
        <div class="text-body2 text-grey-8 q-mt-xs">
          Enable selling-unit categories and customise units for this tenant.
          Price is configured on products — not as a measurement category.
        </div>
      </div>
      <div class="row q-gutter-sm">
        <q-btn outline color="primary" label="Enable all" :loading="saving" @click="setAll(true)" />
        <q-btn outline color="grey-8" label="Disable all" :loading="saving" @click="setAll(false)" />
        <q-btn color="primary" icon="add" label="Custom unit" unelevated @click="customOpen = true" />
      </div>
    </div>

    <q-banner v-if="error" class="bg-negative text-white q-mb-md" rounded>{{ error }}</q-banner>
    <q-banner v-if="info" class="bg-primary text-white q-mb-md" rounded>{{ info }}</q-banner>

    <div class="row q-col-gutter-md">
      <div class="col-12 col-md-4">
        <q-card flat bordered>
          <q-card-section class="text-weight-bold">Selling Unit Categories</q-card-section>
          <q-separator />
          <q-list separator>
            <q-item v-for="cat in categories" :key="cat.id" clickable @click="selectedCategoryId = cat.id">
              <q-item-section>
                <q-item-label>{{ cat.name }}</q-item-label>
                <q-item-label caption>{{ cat.code }} · {{ cat.dimension_family }}</q-item-label>
              </q-item-section>
              <q-item-section side>
                <q-toggle
                  :model-value="cat.enabled"
                  :disable="saving"
                  @update:model-value="(v) => toggleCategory(cat, v)"
                />
              </q-item-section>
            </q-item>
          </q-list>
        </q-card>
      </div>

      <div class="col-12 col-md-8">
        <q-card flat bordered>
          <q-card-section class="row items-center justify-between">
            <div class="text-weight-bold">
              Units
              <span v-if="selectedCategory" class="text-weight-regular text-grey-7">
                — {{ selectedCategory.name }}
              </span>
            </div>
            <q-chip dense outline color="primary">
              {{ filteredUnits.length }} unit(s)
            </q-chip>
          </q-card-section>
          <q-separator />
          <q-table
            flat
            :rows="filteredUnits"
            :columns="unitColumns"
            row-key="id"
            :loading="loading"
            hide-pagination
            :rows-per-page-options="[0]"
          >
            <template #body-cell-enabled="props">
              <q-td :props="props">
                <q-toggle
                  :model-value="props.row.enabled"
                  :disable="saving"
                  @update:model-value="(v) => patchUnit(props.row, { enabled: v })"
                />
              </q-td>
            </template>
            <template #body-cell-fractional="props">
              <q-td :props="props">
                <q-toggle
                  :model-value="props.row.allows_fractional"
                  :disable="saving"
                  @update:model-value="(v) => patchUnit(props.row, { allows_fractional: v })"
                />
              </q-td>
            </template>
            <template #body-cell-precision="props">
              <q-td :props="props">
                <q-input
                  dense
                  type="number"
                  style="max-width: 72px"
                  :model-value="props.row.precision"
                  :disable="saving"
                  @update:model-value="(v) => patchUnit(props.row, { precision: Number(v) })"
                />
              </q-td>
            </template>
            <template #body-cell-display="props">
              <q-td :props="props">
                <div>{{ props.row.display_name }} ({{ props.row.display_abbreviation }})</div>
                <div v-if="!props.row.is_system" class="text-caption text-orange">Custom</div>
              </q-td>
            </template>
          </q-table>
        </q-card>
      </div>
    </div>

    <q-dialog v-model="customOpen" persistent>
      <q-card style="min-width: 360px">
        <q-card-section class="text-weight-bold">Add custom unit</q-card-section>
        <q-card-section class="q-gutter-sm">
          <q-select
            v-model="customForm.category_id"
            :options="categoryOptions"
            emit-value
            map-options
            label="Category"
            dense
            outlined
          />
          <q-input v-model="customForm.name" label="Unit name" dense outlined />
          <q-input v-model="customForm.abbreviation" label="Abbreviation" dense outlined />
          <q-toggle v-model="customForm.allows_fractional_default" label="Allow fractional quantities" />
          <q-input
            v-model.number="customForm.default_precision"
            type="number"
            label="Default precision (0–6)"
            dense
            outlined
          />
        </q-card-section>
        <q-card-actions align="right">
          <q-btn flat label="Cancel" v-close-popup />
          <q-btn color="primary" label="Create" :loading="saving" @click="createCustom" />
        </q-card-actions>
      </q-card>
    </q-dialog>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref } from 'vue'
import { inventoryApi } from '../../api'

const loading = ref(false)
const saving = ref(false)
const error = ref('')
const info = ref('')
const categories = ref([])
const units = ref([])
const selectedCategoryId = ref(null)
const customOpen = ref(false)
const customForm = reactive({
  category_id: null,
  name: '',
  abbreviation: '',
  allows_fractional_default: false,
  default_precision: 0,
})

const unitColumns = [
  { name: 'display', label: 'Unit', field: 'display_name', align: 'left' },
  { name: 'enabled', label: 'Enabled', field: 'enabled', align: 'center' },
  { name: 'fractional', label: 'Fractional', field: 'allows_fractional', align: 'center' },
  { name: 'precision', label: 'Precision', field: 'precision', align: 'center' },
  { name: 'dimension', label: 'Dimension', field: 'dimension_code', align: 'left' },
]

const selectedCategory = computed(() => categories.value.find((c) => c.id === selectedCategoryId.value) || null)
const filteredUnits = computed(() => {
  if (!selectedCategoryId.value) return units.value
  return units.value.filter((u) => u.category_id === selectedCategoryId.value)
})
const categoryOptions = computed(() =>
  categories.value.map((c) => ({ label: c.name, value: c.id })),
)

async function load() {
  loading.value = true
  error.value = ''
  try {
    const { data } = await inventoryApi.getUomSettings()
    categories.value = data.categories || []
    units.value = data.units || []
    if (!selectedCategoryId.value && categories.value.length) {
      selectedCategoryId.value = categories.value[0].id
    }
    info.value = `Catalog: ${data.seed?.categories || 0} categories, ${data.seed?.units || 0} units (Price excluded).`
  } catch (e) {
    error.value = e?.response?.data?.error || e.message || 'Failed to load UOM settings'
  } finally {
    loading.value = false
  }
}

async function toggleCategory(cat, enabled) {
  saving.value = true
  error.value = ''
  try {
    await inventoryApi.setUomCategory(cat.id, { enabled })
    await load()
  } catch (e) {
    error.value = e?.response?.data?.error || e.message || 'Failed to update category'
  } finally {
    saving.value = false
  }
}

async function setAll(enabled) {
  saving.value = true
  error.value = ''
  try {
    await inventoryApi.setUomCategoriesEnabled({ enabled })
    await load()
  } catch (e) {
    error.value = e?.response?.data?.error || e.message || 'Failed to update categories'
  } finally {
    saving.value = false
  }
}

async function patchUnit(unit, patch) {
  saving.value = true
  error.value = ''
  try {
    await inventoryApi.patchUomUnit(unit.id, patch)
    await load()
  } catch (e) {
    error.value = e?.response?.data?.error || e.message || 'Failed to update unit'
  } finally {
    saving.value = false
  }
}

async function createCustom() {
  saving.value = true
  error.value = ''
  try {
    await inventoryApi.createUomCustomUnit({ ...customForm })
    customOpen.value = false
    customForm.name = ''
    customForm.abbreviation = ''
    await load()
  } catch (e) {
    error.value = e?.response?.data?.error || e.message || 'Failed to create custom unit'
  } finally {
    saving.value = false
  }
}

onMounted(load)
</script>
