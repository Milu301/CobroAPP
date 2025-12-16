const { query, pool } = require("../../db/pool");
const { AppError } = require("../../utils/appError");

async function assertRouteBelongsToAdmin(routeId, adminId) {
  const r = await query(
    `SELECT id, admin_id, deleted_at
     FROM routes
     WHERE id = $1`,
    [routeId]
  );
  const route = r.rows[0];
  if (!route || route.deleted_at) throw new AppError(404, "NOT_FOUND", "Ruta no encontrada");
  if (route.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "Ruta no pertenece a tu admin");
  return true;
}

async function assertVendorBelongsToAdmin(vendorId, adminId) {
  const r = await query(
    `SELECT id, admin_id, status, deleted_at
     FROM vendors
     WHERE id = $1`,
    [vendorId]
  );
  const v = r.rows[0];
  if (!v || v.deleted_at) throw new AppError(400, "VALIDATION_ERROR", "vendor_id inválido");
  if (v.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "Vendor no pertenece a tu admin");
  return true;
}

async function assertClientsBelongToAdmin(clientIds, adminId) {
  if (!clientIds || clientIds.length === 0) return true;
  const r = await query(
    `SELECT id
     FROM clients
     WHERE admin_id = $1 AND deleted_at IS NULL AND id = ANY($2::uuid[])`,
    [adminId, clientIds]
  );
  if (r.rows.length !== clientIds.length) {
    throw new AppError(400, "VALIDATION_ERROR", "Uno o más client_id no pertenecen a tu admin o no existen");
  }
  return true;
}

// ---- ROUTES CRUD (ADMIN) ----

async function listRoutes(adminId, { q, status, limit, offset }) {
  const where = ["admin_id = $1", "deleted_at IS NULL"];
  const params = [adminId];
  let idx = 1;

  if (status) {
    params.push(status);
    where.push(`status = $${++idx}`);
  }

  if (q && q.trim() !== "") {
    params.push(`%${q.trim()}%`);
    where.push(`(name ILIKE $${++idx} OR description ILIKE $${idx})`);
  }

  params.push(limit);
  params.push(offset);

  const itemsRes = await query(
    `SELECT id, admin_id, name, description, status, created_at, updated_at
     FROM routes
     WHERE ${where.join(" AND ")}
     ORDER BY created_at DESC
     LIMIT $${idx + 1} OFFSET $${idx + 2}`,
    params
  );

  const totalRes = await query(
    `SELECT COUNT(*)::int AS total
     FROM routes
     WHERE ${where.join(" AND ")}`,
    params.slice(0, idx)
  );

  return { items: itemsRes.rows, total: totalRes.rows[0]?.total || 0 };
}

async function createRoute(adminId, { name, description, status }) {
  const r = await query(
    `INSERT INTO routes (admin_id, name, description, status)
     VALUES ($1,$2,$3,$4)
     RETURNING id, admin_id, name, description, status, created_at, updated_at`,
    [adminId, name, description || null, status]
  );
  return r.rows[0];
}

async function updateRoute(routeId, adminId, patch) {
  const allowed = ["name", "description", "status"];
  const sets = [];
  const params = [];
  let i = 0;

  for (const key of allowed) {
    if (patch[key] === undefined) continue;
    params.push(patch[key]);
    sets.push(`${key} = $${++i}`);
  }

  if (sets.length === 0) throw new AppError(400, "VALIDATION_ERROR", "Nada para actualizar");

  params.push(routeId);
  params.push(adminId);

  const r = await query(
    `UPDATE routes
     SET ${sets.join(", ")}
     WHERE id = $${++i} AND admin_id = $${++i} AND deleted_at IS NULL
     RETURNING id, admin_id, name, description, status, created_at, updated_at`,
    params
  );
  return r.rows[0] || null;
}

async function softDeleteRoute(routeId, adminId) {
  const r = await query(
    `UPDATE routes
     SET deleted_at = now(), status = 'inactive'
     WHERE id = $1 AND admin_id = $2 AND deleted_at IS NULL
     RETURNING id`,
    [routeId, adminId]
  );
  return r.rows[0] || null;
}

// ✅ ADMIN: get current route clients (para UI)
async function getRouteClientsAdmin(adminId, routeId) {
  await assertRouteBelongsToAdmin(routeId, adminId);

  const r = await query(
    `SELECT
        c.id,
        c.name,
        c.phone,
        c.doc_id,
        c.address,
        c.notes,
        c.status,
        rc.visit_order
     FROM route_clients rc
     JOIN clients c ON c.id = rc.client_id
     WHERE rc.route_id = $1
       AND rc.deleted_at IS NULL
       AND rc.is_active = true
       AND c.admin_id = $2
       AND c.deleted_at IS NULL
     ORDER BY rc.visit_order ASC`,
    [routeId, adminId]
  );

  return r.rows;
}

// ---- ROUTE CLIENTS ----

async function setRouteClients(adminId, routeId, clients) {
  await assertRouteBelongsToAdmin(routeId, adminId);

  const clientIds = clients.map((c) => c.client_id);
  await assertClientsBelongToAdmin(clientIds, adminId);

  const db = await pool.connect();
  try {
    await db.query("BEGIN");

    await db.query(
      `UPDATE route_clients
       SET deleted_at = now(), is_active = false
       WHERE route_id = $1 AND deleted_at IS NULL`,
      [routeId]
    );

    if (clients.length > 0) {
      const values = [];
      const params = [];
      let p = 0;

      clients.forEach((c, idx) => {
        const order = c.visit_order ? Number(c.visit_order) : idx + 1;
        params.push(routeId, c.client_id, order);
        values.push(`($${p + 1}, $${p + 2}, $${p + 3}, true)`);
        p += 3;
      });

      await db.query(
        `INSERT INTO route_clients (route_id, client_id, visit_order, is_active)
         VALUES ${values.join(", ")}`,
        params
      );
    }

    await db.query("COMMIT");
    return true;
  } catch (e) {
    await db.query("ROLLBACK");
    throw e;
  } finally {
    db.release();
  }
}

async function reorderRouteClients(adminId, routeId, items) {
  await assertRouteBelongsToAdmin(routeId, adminId);

  const clientIds = items.map((i) => i.client_id);
  await assertClientsBelongToAdmin(clientIds, adminId);

  const values = [];
  const params = [];
  let p = 0;

  items.forEach((it) => {
    params.push(it.client_id, Number(it.visit_order));
    values.push(`($${p + 1}::uuid, $${p + 2}::int)`);
    p += 2;
  });

  params.push(routeId);

  await query(
    `UPDATE route_clients rc
     SET visit_order = v.visit_order, updated_at = now()
     FROM (VALUES ${values.join(", ")}) AS v(client_id, visit_order)
     WHERE rc.route_id = $${p + 1}
       AND rc.client_id = v.client_id
       AND rc.deleted_at IS NULL
       AND rc.is_active = true`,
    params
  );

  return true;
}

// ---- ASSIGNMENTS ----

async function assignRouteToVendor(adminId, routeId, { vendor_id, assigned_date, status, notes }) {
  await assertRouteBelongsToAdmin(routeId, adminId);
  await assertVendorBelongsToAdmin(vendor_id, adminId);

  const exists = await query(
    `SELECT id
     FROM route_assignments
     WHERE admin_id = $1
       AND vendor_id = $2
       AND assigned_date = $3::date
       AND deleted_at IS NULL
       AND status <> 'canceled'
     LIMIT 1`,
    [adminId, vendor_id, assigned_date]
  );
  if (exists.rows[0]) throw new AppError(409, "CONFLICT", "El vendor ya tiene una ruta asignada ese día");

  const r = await query(
    `INSERT INTO route_assignments (admin_id, route_id, vendor_id, assigned_date, status, notes)
     VALUES ($1,$2,$3,$4::date,$5,$6)
     RETURNING id, admin_id, route_id, vendor_id, assigned_date, status, notes, created_at, updated_at`,
    [adminId, routeId, vendor_id, assigned_date, status, notes || null]
  );
  return r.rows[0];
}

// ---- ROUTE DAY (VENDOR) ----

async function getRouteDay(adminId, vendorId, dateStr) {
  const a = await query(
    `SELECT
        ra.id AS assignment_id,
        ra.assigned_date,
        ra.status AS assignment_status,
        ra.notes AS assignment_notes,
        r.id AS route_id,
        r.name AS route_name,
        r.description AS route_description
     FROM route_assignments ra
     JOIN routes r ON r.id = ra.route_id
     WHERE ra.admin_id = $1
       AND ra.vendor_id = $2
       AND ra.assigned_date = $3::date
       AND ra.deleted_at IS NULL
       AND r.deleted_at IS NULL
     ORDER BY ra.created_at DESC
     LIMIT 1`,
    [adminId, vendorId, dateStr]
  );

  const assignment = a.rows[0];
  if (!assignment) return null;

  const clientsRes = await query(
    `SELECT
        c.id,
        c.name,
        c.phone,
        c.doc_id,
        c.address,
        c.notes,
        c.status,
        rc.visit_order,
        lv.visited,
        lv.note AS last_note,
        lv.visited_at AS last_visited_at
     FROM route_clients rc
     JOIN clients c ON c.id = rc.client_id
     LEFT JOIN LATERAL (
        SELECT visited, note, visited_at
        FROM route_visits rv
        WHERE rv.route_assignment_id = $1 AND rv.client_id = c.id
        ORDER BY rv.visited_at DESC
        LIMIT 1
     ) lv ON true
     WHERE rc.route_id = $2
       AND rc.deleted_at IS NULL
       AND rc.is_active = true
       AND c.admin_id = $3
       AND c.deleted_at IS NULL
     ORDER BY rc.visit_order ASC`,
    [assignment.assignment_id, assignment.route_id, adminId]
  );

  return { assignment, clients: clientsRes.rows };
}

// ---- VISITS (VENDOR) ----

async function createRouteVisit(adminId, vendorId, { route_assignment_id, client_id, visited, note, visited_at }) {
  const r = await query(
    `SELECT id, admin_id, vendor_id, route_id, assigned_date, deleted_at
     FROM route_assignments
     WHERE id = $1`,
    [route_assignment_id]
  );
  const asg = r.rows[0];
  if (!asg || asg.deleted_at) throw new AppError(400, "VALIDATION_ERROR", "route_assignment_id inválido");
  if (asg.admin_id !== adminId) throw new AppError(403, "FORBIDDEN", "Asignación no pertenece a tu admin");
  if (asg.vendor_id !== vendorId) throw new AppError(403, "FORBIDDEN", "No es tu asignación");

  const exists = await query(
    `SELECT 1
     FROM route_clients
     WHERE route_id = $1 AND client_id = $2 AND deleted_at IS NULL AND is_active = true
     LIMIT 1`,
    [asg.route_id, client_id]
  );
  if (!exists.rows[0]) throw new AppError(400, "VALIDATION_ERROR", "Cliente no pertenece a esta ruta");

  const v = await query(
    `INSERT INTO route_visits (admin_id, route_assignment_id, client_id, vendor_id, visited, note, visited_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7)
     RETURNING id, admin_id, route_assignment_id, client_id, vendor_id, visited, note, visited_at, created_at`,
    [
      adminId,
      route_assignment_id,
      client_id,
      vendorId,
      !!visited,
      note || null,
      visited_at ? new Date(visited_at) : new Date()
    ]
  );
  return v.rows[0];
}

module.exports = {
  listRoutes,
  createRoute,
  updateRoute,
  softDeleteRoute,
  getRouteClientsAdmin,
  setRouteClients,
  reorderRouteClients,
  assignRouteToVendor,
  getRouteDay,
  createRouteVisit
};
