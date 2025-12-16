const { AppError } = require("../../utils/appError");
const { ok, created } = require("../../utils/response");
const { auditLog } = require("../../services/audit.service");
const {
  listAdminClients,
  listVendorClients,
  getClientById,
  assertVendorBelongsToAdmin,
  createClient,
  updateClient,
  softDeleteClient
} = require("./service");

function requireAdminParamMatch(req) {
  if (req.params.adminId !== req.auth.adminId) {
    throw new AppError(403, "FORBIDDEN", "adminId no coincide con tu sesión");
  }
}

function requireVendorParamMatch(req) {
  if (req.params.vendorId !== req.auth.vendorId) {
    throw new AppError(403, "FORBIDDEN", "vendorId no coincide con tu sesión");
  }
}

async function adminList(req, res) {
  requireAdminParamMatch(req);
  const { q, status, vendor_id, limit, offset } = req.query;
  const result = await listAdminClients(req.auth.adminId, { q, status, vendor_id, limit, offset });
  return ok(res, result.items, { total: result.total, limit, offset });
}

async function adminCreate(req, res) {
  requireAdminParamMatch(req);

  const adminId = req.auth.adminId;
  const { name, phone, doc_id, address, notes, status, vendor_id } = req.body;

  if (vendor_id) await assertVendorBelongsToAdmin(vendor_id, adminId);

  const client = await createClient({
    adminId,
    vendorId: vendor_id,
    name,
    phone,
    doc_id,
    address,
    notes,
    status
  });

  await auditLog({
    adminId,
    actorRole: "admin",
    actorId: adminId,
    action: "CLIENT_CREATE",
    entityType: "client",
    entityId: client.id,
    requestIp: req.ctx.ip,
    userAgent: req.ctx.userAgent,
    requestId: req.ctx.requestId,
    meta: { vendor_id: vendor_id || null }
  });

  return created(res, client);
}

async function vendorList(req, res) {
  requireVendorParamMatch(req);
  const { q, status, limit, offset } = req.query;
  const result = await listVendorClients(req.auth.adminId, req.auth.vendorId, { q, status, limit, offset });
  return ok(res, result.items, { total: result.total, limit, offset });
}

async function getOne(req, res) {
  const clientId = req.params.clientId;
  const client = await getClientById(clientId);
  if (!client || client.deleted_at) throw new AppError(404, "NOT_FOUND", "Cliente no encontrado");

  if (req.auth.role === "admin") {
    if (client.admin_id !== req.auth.adminId) throw new AppError(403, "FORBIDDEN", "No pertenece a tu admin");
  } else {
    if (client.admin_id !== req.auth.adminId) throw new AppError(403, "FORBIDDEN", "No pertenece a tu admin");
    if (client.vendor_id !== req.auth.vendorId) throw new AppError(403, "FORBIDDEN", "No asignado a este vendor");
  }

  return ok(res, client);
}

async function update(req, res) {
  const clientId = req.params.clientId;
  const existing = await getClientById(clientId);
  if (!existing || existing.deleted_at) throw new AppError(404, "NOT_FOUND", "Cliente no encontrado");

  const adminId = req.auth.adminId;

  if (req.auth.role === "admin") {
    if (existing.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "No pertenece a tu admin");
  } else {
    if (existing.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "No pertenece a tu admin");
    if (existing.vendor_id !== req.auth.vendorId) throw new AppError(403, "FORBIDDEN", "No asignado a este vendor");
    if (req.body.vendor_id !== undefined) throw new AppError(403, "FORBIDDEN", "Vendor no puede reasignar cliente");
  }

  if (req.body.vendor_id) await assertVendorBelongsToAdmin(req.body.vendor_id, adminId);

  const patch = {};
  if (req.body.name !== undefined) patch.name = req.body.name;
  if (req.body.phone !== undefined) patch.phone = req.body.phone;
  if (req.body.doc_id !== undefined) patch.doc_id = req.body.doc_id;
  if (req.body.address !== undefined) patch.address = req.body.address;
  if (req.body.notes !== undefined) patch.notes = req.body.notes;
  if (req.body.status !== undefined) patch.status = req.body.status;
  if (req.body.vendor_id !== undefined) patch.vendor_id = req.body.vendor_id;

  const updated = await updateClient(clientId, adminId, patch);
  if (!updated) throw new AppError(404, "NOT_FOUND", "Cliente no encontrado");

  await auditLog({
    adminId,
    vendorId: req.auth.role === "vendor" ? req.auth.vendorId : null,
    actorRole: req.auth.role,
    actorId: req.auth.role === "admin" ? adminId : req.auth.vendorId,
    action: "CLIENT_UPDATE",
    entityType: "client",
    entityId: clientId,
    requestIp: req.ctx.ip,
    userAgent: req.ctx.userAgent,
    requestId: req.ctx.requestId,
    meta: { fields: Object.keys(patch) }
  });

  return ok(res, updated);
}

async function remove(req, res) {
  const clientId = req.params.clientId;
  const existing = await getClientById(clientId);
  if (!existing || existing.deleted_at) throw new AppError(404, "NOT_FOUND", "Cliente no encontrado");

  const adminId = req.auth.adminId;

  if (req.auth.role === "admin") {
    if (existing.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "No pertenece a tu admin");
  } else {
    if (existing.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "No pertenece a tu admin");
    if (existing.vendor_id !== req.auth.vendorId) throw new AppError(403, "FORBIDDEN", "No asignado a este vendor");
  }

  const deleted = await softDeleteClient(clientId, adminId);
  if (!deleted) throw new AppError(404, "NOT_FOUND", "Cliente no encontrado");

  await auditLog({
    adminId,
    vendorId: req.auth.role === "vendor" ? req.auth.vendorId : null,
    actorRole: req.auth.role,
    actorId: req.auth.role === "admin" ? adminId : req.auth.vendorId,
    action: "CLIENT_DELETE",
    entityType: "client",
    entityId: clientId,
    requestIp: req.ctx.ip,
    userAgent: req.ctx.userAgent,
    requestId: req.ctx.requestId,
    meta: {}
  });

  return ok(res, { id: clientId, deleted: true });
}

module.exports = { adminList, adminCreate, vendorList, getOne, update, remove };
