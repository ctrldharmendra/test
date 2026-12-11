import db from "./db";
import { deleteImage, uploadImage } from "./cloudinaryUpload";

// Shared helpers for the news APIs. Keeping SQL shape and validation here
// means every route returns the same news object and worded errors.

export const NEWS_LIMIT_DEFAULT = 20;
export const NEWS_LIMIT_MAX = 50;
export const NEWS_MAX_IMAGE_BYTES = 5 * 1024 * 1024;
export const NEWS_PARA_MAX_LENGTH = 5000;
export const NEWS_IMAGE_TYPES = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
};

// n.* + poster columns. Callers add their own FROM/JOIN/WHERE.
export const NEWS_SELECT_COLUMNS = `
  n.id,
  n.heading,
  n.para,
  n.image_url,
  n.created_at,
  u.id AS poster_id,
  u.username,
  u.fullname
`;

export const NEWS_FROM = `
  FROM news n
  LEFT JOIN users u ON u.id = n.posted_by
`;

export function clampLimit(value, fallback = NEWS_LIMIT_DEFAULT) {
  if (value === null || value === undefined || value === "") return fallback;
  const numeric = Number(value);
  if (!Number.isFinite(numeric)) return fallback;
  return Math.min(NEWS_LIMIT_MAX, Math.max(1, Math.floor(numeric)));
}

export function parseCursor(value) {
  if (value === null || value === undefined || value === "") return null;
  const numeric = Number(value);
  if (!Number.isInteger(numeric) || numeric <= 0) return null;
  return numeric;
}

export function parsePositiveInt(value) {
  if (value === null || value === undefined || value === "") return null;
  const numeric = Number(value);
  if (!Number.isInteger(numeric) || numeric <= 0) return null;
  return numeric;
}

export function formatNews(row, categories = []) {
  return {
    id: Number(row.id),
    heading: row.heading,
    para: row.para ?? "",
    imageUrl: row.image_url,
    createdAt: row.created_at,
    categories,
    postedBy: row.poster_id
      ? {
          id: Number(row.poster_id),
          username: row.username,
          fullName: row.fullname,
        }
      : null,
  };
}

// One query for a whole page of ids — never N+1.
export async function getCategoriesForNewsIds(ids) {
  const map = new Map();

  const numericIds = (ids || [])
    .map((id) => Number(id))
    .filter((id) => Number.isInteger(id) && id > 0);

  if (!numericIds.length) return map;

  const placeholders = numericIds.map(() => "?").join(", ");

  const [rows] = await db.execute(
    `
      SELECT m.news_id, c.id, c.slug, c.label
      FROM news_category_map m
      INNER JOIN news_categories c ON c.id = m.category_id
      WHERE m.news_id IN (${placeholders})
      ORDER BY c.id
    `,
    numericIds
  );

  for (const row of rows) {
    const key = Number(row.news_id);
    if (!map.has(key)) map.set(key, []);
    map.get(key).push({
      id: Number(row.id),
      slug: row.slug,
      label: row.label,
    });
  }

  return map;
}

export async function attachCategories(rows) {
  const categoryMap = await getCategoriesForNewsIds(rows.map((row) => row.id));

  return rows.map((row) =>
    formatNews(row, categoryMap.get(Number(row.id)) || [])
  );
}

export async function findNewsRow(id) {
  const [rows] = await db.execute(
    `
      SELECT ${NEWS_SELECT_COLUMNS}
      ${NEWS_FROM}
      WHERE n.id = ?
      LIMIT 1
    `,
    [id]
  );

  return rows[0] || null;
}

export async function getNewsById(id) {
  const row = await findNewsRow(id);
  if (!row) return null;

  const categoryMap = await getCategoriesForNewsIds([row.id]);
  return formatNews(row, categoryMap.get(Number(row.id)) || []);
}

// Accepts repeated form fields (categoryIds=1&categoryIds=2) as well as a
// single JSON array string (categoryIds=[1,2]). Returns { ids } or { error }.
export function parseCategoryIds(rawValues) {
  let values = Array.isArray(rawValues) ? rawValues : [rawValues];
  values = values.filter((value) => value !== null && value !== undefined);

  if (values.length === 1 && typeof values[0] === "string") {
    const only = values[0].trim();

    if (only.startsWith("[")) {
      try {
        const parsed = JSON.parse(only);
        if (!Array.isArray(parsed)) {
          return { error: "categoryIds must be an array of numbers" };
        }
        values = parsed;
      } catch (error) {
        return { error: "categoryIds is not valid JSON" };
      }
    } else if (only.includes(",")) {
      values = only.split(",");
    }
  }

  const ids = [];

  for (const value of values) {
    if (typeof value === "string" && value.trim() === "") continue;
    const numeric = Number(value);
    if (!Number.isInteger(numeric) || numeric <= 0) {
      return { error: "categoryIds must contain positive integers" };
    }
    ids.push(numeric);
  }

  return { ids: [...new Set(ids)] };
}

// The paragraph is plain text rendered as React children, never as HTML.
// Returns { para } trimmed, or { error } when missing/oversized.
export function validateNewsPara(rawValue, { required = true } = {}) {
  const para = String(rawValue ?? "").trim();

  if (!para) {
    return required ? { error: "Para is required" } : { para: null };
  }

  if (para.length > NEWS_PARA_MAX_LENGTH) {
    return { error: `Para must be ${NEWS_PARA_MAX_LENGTH} characters or less` };
  }

  return { para };
}

// Every news needs 1..7 real categories, even though MySQL cannot enforce it.
export async function validateNewsCategories(ids) {
  if (!Array.isArray(ids) || ids.length < 1 || ids.length > 7) {
    return { error: "Select between 1 and 7 categories" };
  }

  const placeholders = ids.map(() => "?").join(", ");

  const [rows] = await db.execute(
    `
      SELECT id, slug, label
      FROM news_categories
      WHERE id IN (${placeholders})
      ORDER BY id
    `,
    ids
  );

  if (rows.length !== ids.length) {
    return { error: "One or more selected categories do not exist" };
  }

  return {
    categories: rows.map((row) => ({
      id: Number(row.id),
      slug: row.slug,
      label: row.label,
    })),
  };
}

// Returns { file } when valid, { file: null } when optional and absent,
// or { error } for a missing/unsupported/oversized upload.
export function validateNewsImage(file, { required = false } = {}) {
  const hasFile = file instanceof File && file.size > 0;

  if (!hasFile) {
    return required ? { error: "Image is required" } : { file: null };
  }

  if (!NEWS_IMAGE_TYPES[file.type]) {
    return { error: "Image must be a JPEG, PNG or WebP file" };
  }

  if (file.size > NEWS_MAX_IMAGE_BYTES) {
    return { error: "Image must be 5MB or smaller" };
  }

  return { file };
}

export async function uploadNewsImage(file) {
  return uploadImage(file, { folder: "news" });
}

export async function deleteNewsImage(url) {
  if (!url) return false;

  try {
    return await deleteImage({ url });
  } catch (error) {
    console.error("Failed to delete news image:", error);
    return false;
  }
}

// Admins are not rows in users, so link posted_by only when the admin mail
// also belongs to a real user; otherwise leave it NULL (allowed by schema).
export async function resolvePosterId(mail) {
  if (!mail) return null;

  const [rows] = await db.execute(
    "SELECT id FROM users WHERE email = ? LIMIT 1",
    [mail]
  );

  return rows[0]?.id ?? null;
}
