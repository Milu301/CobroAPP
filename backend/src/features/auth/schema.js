const { z } = require("zod");

const loginSchema = z.object({
  email: z.string().email().max(200),
  password: z.string().min(6).max(200)
});

module.exports = { loginSchema };
