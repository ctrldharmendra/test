import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { authenticateNewsAdmin } from "@/lib/newsAdminAuth";
import {
  deleteNewsImage,
  findNewsRow,
  getCategoriesForNewsIds,
  getNewsById,
  formatNews,
  parseCategoryIds,
  parsePositiveInt,
  uploadNewsImage,
  validateNewsCategories,
  validateNewsImage,
  validateNewsPara,
} from "@/lib/news";

// GET /api/news/[id] — news object + viewCount + seenByMe.
export async function GET(request, { params }) {
  let loggedInUserId = null;

  const userAuth = await authenticateAccessToken(request);

  if (userAuth.error) {
    const adminAuth = await authenticateNewsAdmin(request);
    if (adminAuth.error) {
      return NextResponse.json(
        { success: false, message: "Authentication required" },
        { status: 401 }
      );
    }
  } else {
    loggedInUserId = userAuth.user?.id ?? null;
  }

  try {
    const { id } = await params;
    const newsId = parsePositiveInt(id);

    if (!newsId) {
      return NextResponse.json(
        { success: false, message: "Invalid news id" },
        { status: 400 }
      );
    }

    const row = await findNewsRow(newsId);

    if (!row) {
      return NextResponse.json(
        { success: false, message: "News not found" },
        { status: 404 }
      );
    }

    const categoryMap = await getCategoriesForNewsIds([newsId]);
    let seenByMe = false;

    const [countRows] = await db.execute(
      "SELECT COUNT(*) AS view_count FROM news_views WHERE news_id = ?",
      [newsId]
    );

    if (loggedInUserId) {
      const [seenRows] = await db.execute(
        "SELECT id FROM news_views WHERE news_id = ? AND user_id = ? LIMIT 1",
        [newsId, loggedInUserId]
      );
      seenByMe = seenRows.length > 0;
    }

    return NextResponse.json(
      {
        success: true,
        news: {
          ...formatNews(row, categoryMap.get(newsId) || []),
          viewCount: Number(countRows[0]?.view_count || 0),
          seenByMe,
        },
      },
      { status: 200 }
    );
  } catch (error) {
    console.error("Get news detail error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to load news" },
      { status: 500 }
    );
  }
}

// PUT /api/news/[id] — edit (news admin only; every admin manages all news).
export async function PUT(request, { params }) {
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
    const { id } = await params;
    const newsId = parsePositiveInt(id);

    if (!newsId) {
      return NextResponse.json(
        { success: false, message: "Invalid news id" },
        { status: 400 }
      );
    }

    const existing = await findNewsRow(newsId);

    if (!existing) {
      return NextResponse.json(
        { success: false, message: "News not found" },
        { status: 404 }
      );
    }

    const formData = await request.formData();

    const headingProvided = formData.has("heading");
    const paraProvided = formData.has("para");
    const imageField = formData.get("image");
    const imageProvided = imageField instanceof File && imageField.size > 0;
    const rawCategoryIds = formData.getAll("categoryIds");
    const categoriesProvided = rawCategoryIds.length > 0;

    if (
      !headingProvided &&
      !paraProvided &&
      !imageProvided &&
      !categoriesProvided
    ) {
      return NextResponse.json(
        {
          success: false,
          message: "Provide heading, para, image or categoryIds to update",
        },
        { status: 400 }
      );
    }

    let heading = null;

    if (headingProvided) {
      heading = String(formData.get("heading") ?? "").trim();

      if (!heading) {
        return NextResponse.json(
          { success: false, message: "Heading cannot be empty" },
          { status: 400 }
        );
      }

      if (heading.length > 255) {
        return NextResponse.json(
          {
            success: false,
            message: "Heading must be 255 characters or less",
          },
          { status: 400 }
        );
      }
    }

    let para = null;

    if (paraProvided) {
      const paraResult = validateNewsPara(formData.get("para"));

      if (paraResult.error) {
        return NextResponse.json(
          { success: false, message: paraResult.error },
          { status: 400 }
        );
      }

      para = paraResult.para;
    }

    let categoryIds = null;

    if (categoriesProvided) {
      const parsed = parseCategoryIds(rawCategoryIds);

      if (parsed.error) {
        return NextResponse.json(
          { success: false, message: parsed.error },
          { status: 400 }
        );
      }

      const categoriesResult = await validateNewsCategories(parsed.ids);

      if (categoriesResult.error) {
        return NextResponse.json(
          { success: false, message: categoriesResult.error },
          { status: 400 }
        );
      }

      categoryIds = parsed.ids;
    }

    if (imageProvided) {
      const imageResult = validateNewsImage(imageField, { required: true });

      if (imageResult.error) {
        return NextResponse.json(
          { success: false, message: imageResult.error },
          { status: 400 }
        );
      }

      uploadedImage = await uploadNewsImage(imageResult.file);
    }

    connection = await db.getConnection();
    await connection.beginTransaction();

    const updates = [];
    const updateParams = [];

    if (headingProvided) {
      updates.push("heading = ?");
      updateParams.push(heading);
    }

    if (para) {
      updates.push("para = ?");
      updateParams.push(para);
    }

    if (uploadedImage) {
      updates.push("image_url = ?");
      updateParams.push(uploadedImage.url);
    }

    if (updates.length > 0) {
      updateParams.push(newsId);
      await connection.execute(
        `UPDATE news SET ${updates.join(", ")} WHERE id = ?`,
        updateParams
      );
    }

    if (categoryIds) {
      await connection.execute(
        "DELETE FROM news_category_map WHERE news_id = ?",
        [newsId]
      );

      const placeholders = categoryIds.map(() => "(?, ?)").join(", ");
      const mapParams = categoryIds.flatMap((categoryId) => [
        newsId,
        categoryId,
      ]);

      await connection.execute(
        `INSERT INTO news_category_map (news_id, category_id) VALUES ${placeholders}`,
        mapParams
      );
    }

    await connection.commit();

    // Old image is removed only once the database change is durable.
    if (uploadedImage && existing.image_url) {
      await deleteNewsImage(existing.image_url);
    }

    const news = await getNewsById(newsId);

    return NextResponse.json(
      { success: true, message: "News updated successfully", news },
      { status: 200 }
    );
  } catch (error) {
    console.error("Update news error:", error);

    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Update news rollback error:", rollbackError);
      }
    }

    // The transaction failed, so the newly uploaded image is orphaned.
    if (uploadedImage?.url) {
      await deleteNewsImage(uploadedImage.url);
    }

    return NextResponse.json(
      { success: false, message: "Failed to update news" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}

// DELETE /api/news/[id] — admin only. Category/view rows cascade in MySQL.
export async function DELETE(request, { params }) {
  const adminAuth = await authenticateNewsAdmin(request);

  if (adminAuth.error) {
    return NextResponse.json(
      { success: false, message: adminAuth.error },
      { status: adminAuth.status }
    );
  }

  try {
    const { id } = await params;
    const newsId = parsePositiveInt(id);

    if (!newsId) {
      return NextResponse.json(
        { success: false, message: "Invalid news id" },
        { status: 400 }
      );
    }

    const existing = await findNewsRow(newsId);

    if (!existing) {
      return NextResponse.json(
        { success: false, message: "News not found" },
        { status: 404 }
      );
    }

    await db.execute("DELETE FROM news WHERE id = ?", [newsId]);

    // Best effort: the row is already gone, a failed unlink must not fail the
    // request (deleteNewsImage logs and returns false).
    await deleteNewsImage(existing.image_url);

    return NextResponse.json({ success: true }, { status: 200 });
  } catch (error) {
    console.error("Delete news error:", error);
    return NextResponse.json(
      { success: false, message: "Failed to delete news" },
      { status: 500 }
    );
  }
}
