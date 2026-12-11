import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import {
  attachCategories,
  clampLimit,
  parseCursor,
  parsePositiveInt,
} from "@/lib/news";

// GET /api/news/seen — "News seen by you", most recently seen first.
// Cursor is news_views.id (monotonic, so it matches seen order).
export async function GET(request) {
  const auth = await authenticateAccessToken(request);

  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  const loggedInUserId = auth.user?.id;

  if (!loggedInUserId) {
    return NextResponse.json(
      { success: false, message: "Unable to identify logged-in user" },
      { status: 401 }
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

    const queryParams = [loggedInUserId];
    let where = "WHERE nv.user_id = ?";

    if (cursor) {
      where += " AND nv.id < ?";
      queryParams.push(cursor);
    }

    if (categoryId) {
      where += `
        AND EXISTS (
          SELECT 1 FROM news_category_map m
          WHERE m.news_id = n.id AND m.category_id = ?
        )
      `;
      queryParams.push(categoryId);
    }

    queryParams.push(limit);

    const [rows] = await db.execute(
      `
        SELECT
          nv.id AS seen_id,
          nv.first_seen_at,
          n.id,
          n.heading,
          n.para,
          n.image_url,
          n.created_at,
          u.id AS poster_id,
          u.username,
          u.fullname
        FROM news_views nv
        INNER JOIN news n ON n.id = nv.news_id
        LEFT JOIN users u ON u.id = n.posted_by
        ${where}
        ORDER BY nv.id DESC
        LIMIT ?
      `,
      queryParams
    );

    const formatted = await attachCategories(rows);
    const news = formatted.map((item, index) => ({
      ...item,
      seenId: Number(rows[index].seen_id),
      seenAt: rows[index].first_seen_at,
    }));

    const nextCursor = news.length > 0 ? news[news.length - 1].seenId : null;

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
    console.error("Get seen news error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load seen news" },
      { status: 500 }
    );
  }
}
