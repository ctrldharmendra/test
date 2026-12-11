import jwt from "jsonwebtoken";
import db from "./db";

// News admins are a separate identity from normal users (news_admin table).
// Their session lives in its own cookie so a normal user login can never
// manage news, and an admin session alone can only read the admin pages.
export const NEWS_ADMIN_COOKIE = "newsAdminToken";

const getSecret = () =>
  process.env.NEWS_ADMIN_TOKEN_SECRET || process.env.ACCESS_TOKEN_SECRET;

export const NEWS_ADMIN_COOKIE_OPTIONS = {
  httpOnly: true,
  secure: process.env.NODE_ENV === "production",
  sameSite: process.env.NODE_ENV === "production" ? "none" : "lax",
  path: "/",
  maxAge: 7 * 24 * 60 * 60, // 7 days
};

export function createNewsAdminToken(admin) {
  return jwt.sign(
    {
      adminId: admin.id,
      mail: admin.mail,
      role: "news_admin",
    },
    getSecret(),
    { expiresIn: "7d" }
  );
}

// Middleware-style guard for every news write endpoint.
// Accepts the newsAdminToken cookie or an Authorization: Bearer header.
export async function authenticateNewsAdmin(request) {
  let token = null;

  const authHeader = request.headers.get("authorization") || "";
  if (authHeader.startsWith("Bearer ")) {
    token = authHeader.slice(7);
  }

  if (!token) {
    token = request.cookies.get(NEWS_ADMIN_COOKIE)?.value;
  }

  if (!token) {
    return { error: "News admin login required", status: 401 };
  }

  try {
    const decoded = jwt.verify(token, getSecret());

    if (decoded?.role !== "news_admin") {
      return { error: "Not a news admin", status: 403 };
    }

    const [rows] = await db.execute(
      "SELECT id, mail FROM news_admin WHERE id = ? LIMIT 1",
      [decoded.adminId]
    );

    if (!rows.length) {
      return { error: "News admin no longer exists", status: 401 };
    }

    return { admin: rows[0], error: null };
  } catch (error) {
    return { error: "Invalid or expired news admin session", status: 401 };
  }
}
