import { Request, Response } from 'express';
import { actorFromRequest } from '../catalog/catalog-rbac.middleware';
import { CatalogForbiddenError } from '../catalog/catalog-permissions';
import { UomService, UomPersistenceError } from '../services/uom/uom.service';
import { resolveAuthoritativeTenantId } from '../utils/finance-tenant';

function tenantFromRequest(req: Request, res: Response): string | null {
  try {
    return resolveAuthoritativeTenantId(req);
  } catch (err: any) {
    res.status(err?.status || 403).json({ error: err?.message || 'Forbidden' });
    return null;
  }
}

function handleUomError(res: Response, e: any) {
  if (e instanceof UomPersistenceError || e?.code === 'UOM_PERSISTENCE_UNAVAILABLE') {
    return res.status(503).json({
      error: e.message || 'UOM persistence is unavailable',
      code: 'UOM_PERSISTENCE_UNAVAILABLE',
    });
  }
  if (e instanceof CatalogForbiddenError || e?.code === 'CATALOG_FORBIDDEN') {
    return res.status(403).json({ error: e.message, code: e.code || 'CATALOG_FORBIDDEN' });
  }
  const status = e?.status || 500;
  return res.status(status).json({ error: e.message, code: e.code });
}

/** Live path always uses Supabase-backed UomService.getLive() — no memory fallback. */
function svc(): UomService {
  return UomService.getLive();
}

export class UomController {
  static async getSettings(req: Request, res: Response) {
    try {
      const tenantId = tenantFromRequest(req, res);
      if (!tenantId) return;
      const data = await svc().getSettings(actorFromRequest(req), tenantId);
      return res.status(200).json(data);
    } catch (e: any) {
      return handleUomError(res, e);
    }
  }

  static async setCategory(req: Request, res: Response) {
    try {
      const tenantId = tenantFromRequest(req, res);
      if (!tenantId) return;
      const row = await svc().setCategoryEnabled(actorFromRequest(req), tenantId, req.params.categoryId, {
        enabled: req.body?.enabled,
      });
      return res.status(200).json(row);
    } catch (e: any) {
      return handleUomError(res, e);
    }
  }

  static async setAllCategories(req: Request, res: Response) {
    try {
      const tenantId = tenantFromRequest(req, res);
      if (!tenantId) return;
      if (typeof req.body?.enabled !== 'boolean') {
        return res.status(422).json({ error: 'enabled must be boolean', code: 'UOM_VALIDATION' });
      }
      const rows = await svc().setAllCategoriesEnabled(actorFromRequest(req), tenantId, req.body.enabled);
      return res.status(200).json({ updated: rows.length, settings: rows });
    } catch (e: any) {
      return handleUomError(res, e);
    }
  }

  static async patchUnit(req: Request, res: Response) {
    try {
      const tenantId = tenantFromRequest(req, res);
      if (!tenantId) return;
      const row = await svc().patchUnitSetting(actorFromRequest(req), tenantId, req.params.unitId, req.body || {});
      return res.status(200).json(row);
    } catch (e: any) {
      return handleUomError(res, e);
    }
  }

  static async createCustomUnit(req: Request, res: Response) {
    try {
      const tenantId = tenantFromRequest(req, res);
      if (!tenantId) return;
      const unit = await svc().createCustomUnit(actorFromRequest(req), tenantId, req.body || {});
      return res.status(201).json(unit);
    } catch (e: any) {
      return handleUomError(res, e);
    }
  }

  static async deactivateCustomUnit(req: Request, res: Response) {
    try {
      const tenantId = tenantFromRequest(req, res);
      if (!tenantId) return;
      const unit = await svc().deactivateCustomUnit(actorFromRequest(req), tenantId, req.params.unitId);
      return res.status(200).json(unit);
    } catch (e: any) {
      return handleUomError(res, e);
    }
  }
}
