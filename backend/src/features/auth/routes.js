const express = require("express");
const { asyncHandler } = require("../../utils/asyncHandler");
const { authLimiter } = require("../../middlewares/rateLimit");
const { loginSchema } = require("./schema");
const { adminLogin, vendorLogin } = require("./controller");

const authRoutes = express.Router();

authRoutes.post("/admin/login", authLimiter, asyncHandler(async (req, res) => {
  req.body = loginSchema.parse(req.body);
  return adminLogin(req, res);
}));

authRoutes.post("/vendor/login", authLimiter, asyncHandler(async (req, res) => {
  req.body = loginSchema.parse(req.body);
  return vendorLogin(req, res);
}));

module.exports = { authRoutes };
