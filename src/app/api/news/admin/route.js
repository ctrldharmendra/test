import { NextResponse } from "next/server";
import db from "@/lib/db";
import { authenticateNewsAdmin } from "@/lib/newsAdminAuth";
import {
  attachCategories,
  clampLimit,
  NEWS_FROM,
  NEWS_SELECT_COLUMNS,
  parseCursor,
  parsePositiveInt,
} from "@/lib/news";

// GET /api/news/admin — every news item, for the management dashboard.
// Same cursor shape as the public feed; no seen filter.
export async function GET(request) {
  const adminAuth = await authenticateNewsAdmin(request);

  if (adminAuth.error) {
    return NextResponse.json(
      { success: false, message: adminAuth.error },
      { status: adminAuth.status }
    );
  }

  try {
    const { searchParams } = new URL(request.url);
    const limit = clampLimit(searchParams.get("limit"));
    const cursor = parseCursor(searchParams.get("cursor"));
    const categoryId = parsePositiveInt(searchParams.get("categoryId"));

    if (searchParams.get("categoryId") && !categoryId) {
      return NextResponse.json(
        { success: false, message: "categoryId must be a positive integer" },
        { status: 400 }
      );
    }

    const queryParams = [];
    const conditions = [];

    if (cursor) {
      conditions.push("n.id < ?");
      queryParams.push(cursor);
    }

    if (categoryId) {
      conditions.push(`
        EXISTS (
          SELECT 1 FROM news_category_map m
          WHERE m.news_id = n.id AND m.category_id = ?
        )
      `);
      queryParams.push(categoryId);
    }

    const where = conditions.length
      ? `WHERE ${conditions.join(" AND ")}`
      : "";

    queryParams.push(limit);

    const [rows] = await db.execute(
      `
        SELECT ${NEWS_SELECT_COLUMNS}
        ${NEWS_FROM}
        ${where}
        ORDER BY n.id DESC
        LIMIT ?
      `,
      queryParams
    );

    const news = await attachCategories(rows);
    const nextCursor = news.length > 0 ? news[news.length - 1].id : null;

    return NextResponse.json(
      {
        success: true,
        count: news.length,
        news,
        nextCursor,
        hasMore: news.length === limit,
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get admin news error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load news" },
      { status: 500 }
    );
  }
}
