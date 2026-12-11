import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { authenticateNewsAdmin } from "@/lib/newsAdminAuth";
import {
  attachCategories,
  clampLimit,
  deleteNewsImage,
  getNewsById,
  NEWS_FROM,
  NEWS_SELECT_COLUMNS,
  parseCategoryIds,
  parseCursor,
  parsePositiveInt,
  resolvePosterId,
  uploadNewsImage,
  validateNewsCategories,
  validateNewsImage,
  validateNewsPara,
} from "@/lib/news";

// GET /api/news — unseen-only slider feed for the logged-in user.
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
    let where = "WHERE nv.id IS NULL";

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
        SELECT ${NEWS_SELECT_COLUMNS}
        ${NEWS_FROM}
        LEFT JOIN news_views nv
          ON nv.news_id = n.id AND nv.user_id = ?
        ${where}
        ORDER BY n.id DESC
        LIMIT ?
      `,
      queryParams
    );

    const news = await attachCategories(rows);
    const nextCursor =
      news.length > 0 ? news[news.length - 1].id : null;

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
    console.error("Get news feed error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load news" },
      { status: 500 }
    );
  }
}

// POST /api/news — create news (news admin only).
export async function POST(request) {
  const adminAuth = await authenticateNewsAdmin(request);

  if (adminAuth.error) {
    return NextResponse.json(
      { success: false, message: adminAuth.error },
      { status: adminAuth.status }
    );
  }

  let uploadedImage = null;
  let connection = null;

  try {
    const formData = await request.formData();

    const heading = String(formData.get("heading") ?? "").trim();
    const paraResult = validateNewsPara(formData.get("para"));
    const image = formData.get("image");
    const categoryIdsResult = parseCategoryIds(formData.getAll("categoryIds"));

    if (!heading) {
      return NextResponse.json(
        { success: false, message: "Heading is required" },
        { status: 400 }
      );
    }

    if (heading.length > 255) {
      return NextResponse.json(
        { success: false, message: "Heading must be 255 characters or less" },
        { status: 400 }
      );
    }

    if (paraResult.error) {
      return NextResponse.json(
        { success: false, message: paraResult.error },
        { status: 400 }
      );
    }

    if (categoryIdsResult.error) {
      return NextResponse.json(
        { success: false, message: categoryIdsResult.error },
        { status: 400 }
      );
    }

    const categoriesResult = await validateNewsCategories(
      categoryIdsResult.ids
    );

    if (categoriesResult.error) {
      return NextResponse.json(
        { success: false, message: categoriesResult.error },
        { status: 400 }
      );
    }

    const imageResult = validateNewsImage(image, { required: true });

    if (imageResult.error) {
      return NextResponse.json(
        { success: false, message: imageResult.error },
        { status: 400 }
      );
    }

    uploadedImage = await uploadNewsImage(imageResult.file);

    const postedBy = await resolvePosterId(adminAuth.admin.mail);

    connection = await db.getConnection();
    await connection.beginTransaction();

    const [insertResult] = await connection.execute(
      "INSERT INTO news (posted_by, heading, para, image_url) VALUES (?, ?, ?, ?)",
      [postedBy, heading, paraResult.para, uploadedImage.url]
    );

    const newsId = insertResult.insertId;
    const placeholders = categoryIdsResult.ids
      .map(() => "(?, ?)")
      .join(", ");
    const mapParams = categoryIdsResult.ids.flatMap((categoryId) => [
      newsId,
      categoryId,
    ]);

    await connection.execute(
      `INSERT INTO news_category_map (news_id, category_id) VALUES ${placeholders}`,
      mapParams
    );

    await connection.commit();

    const news = await getNewsById(newsId);

    return NextResponse.json(
      { success: true, message: "News created successfully", news },
      { status: 201 }
    );
  } catch (error) {
    console.error("Create news error:", error);

    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Create news rollback error:", rollbackError);
      }
    }

    if (uploadedImage?.url) {
      await deleteNewsImage(uploadedImage.url);
    }

    return NextResponse.json(
      { success: false, message: "Failed to create news" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}
