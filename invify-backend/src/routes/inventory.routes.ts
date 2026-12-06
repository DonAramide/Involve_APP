import { Router } from 'express';
import { InventoryController } from '../controllers/inventory.controller';
import { UomController } from '../controllers/uom.controller';
import { requireCatalogPermission } from '../catalog/catalog-rbac.middleware';

const router = Router();

// Units of Measurement (Phase A — catalog + tenant settings only; no stock mutation)
router.get('/uom/settings', requireCatalogPermission('catalog.view'), UomController.getSettings);
router.post('/uom/categories/enable-all', requireCatalogPermission('catalog.uom.manage'), UomController.setAllCategories);
router.patch('/uom/categories/:categoryId', requireCatalogPermission('catalog.uom.manage'), UomController.setCategory);
router.patch('/uom/units/:unitId', requireCatalogPermission('catalog.uom.manage'), UomController.patchUnit);
router.post('/uom/units/custom', requireCatalogPermission('catalog.uom.manage'), UomController.createCustomUnit);
router.post('/uom/units/:unitId/deactivate', requireCatalogPermission('catalog.uom.manage'), UomController.deactivateCustomUnit);

// Products / Items
router.get('/products', requireCatalogPermission('catalog.view'), InventoryController.searchItems);
router.post('/products/bulk-sync', requireCatalogPermission('catalog.view'), InventoryController.bulkSyncItems); // Mobile bulk web sync — inventory only after first upload
router.get('/products/:id', requireCatalogPermission('catalog.view'), InventoryController.getItem);
router.post('/products', requireCatalogPermission('catalog.create'), InventoryController.createItem);
router.put('/products/:id', requireCatalogPermission('catalog.update'), InventoryController.updateItem);
router.delete('/products/:id', requireCatalogPermission('catalog.delete'), InventoryController.archiveItem);

// Stock
router.get('/stock/low', requireCatalogPermission('catalog.inventory.view'), InventoryController.getLowStock);
router.get('/stock/out', requireCatalogPermission('catalog.inventory.view'), InventoryController.getOutOfStock);
router.get('/stock/summary', requireCatalogPermission('catalog.inventory.view'), InventoryController.getStockSummary);
router.get('/stock/:id/history', requireCatalogPermission('catalog.inventory.view'), InventoryController.getStockHistory);
router.post('/stock/:id/add', requireCatalogPermission('catalog.inventory.adjust'), InventoryController.addStock);

// Categories
router.get('/categories', requireCatalogPermission('catalog.view'), InventoryController.getCategories);
router.post('/categories', requireCatalogPermission('catalog.category.manage'), InventoryController.createCategory);
router.patch('/categories/:id', requireCatalogPermission('catalog.category.manage'), InventoryController.updateCategory);

// Suppliers
router.get('/suppliers', InventoryController.getSuppliers);
router.post('/suppliers', InventoryController.createSupplier);

export default router;
