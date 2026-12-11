import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import {
  attachCategories,
  clampLimit,
  NEWS_FROM,
  NEWS_SELECT_COLUMNS,
  parseCursor,
  parsePositiveInt,
} from "@/lib/news";

// GET /api/news/today — every news posted today (seen and unseen alike).
// "Today" is the database server's date; seenByMe tells the client which.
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
    let where = `
      WHERE n.created_at >= CURDATE()
        AND n.created_at < CURDATE() + INTERVAL 1 DAY
    `;

    if (cursor) {
      where += " AND n.id < ?";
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
          ${NEWS_SELECT_COLUMNS},
          nv.id AS seen_view_id,
          nv.first_seen_at
        ${NEWS_FROM}
        LEFT JOIN news_views nv
          ON nv.news_id = n.id AND nv.user_id = ?
        ${where}
        ORDER BY n.id DESC
        LIMIT ?
      `,
      queryParams
    );

    const formatted = await attachCategories(rows);
    const news = formatted.map((item, index) => ({
      ...item,
      seenByMe: Boolean(rows[index].seen_view_id),
      seenAt: rows[index].first_seen_at ?? null,
    }));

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
    console.error("Get today news error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load today's news" },
      { status: 500 }
    );
  }
}
