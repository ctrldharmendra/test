import { NextResponse } from "next/server";
import jwt from "jsonwebtoken";
import ms from "ms";
import db from "./db";
import authenticateAccessToken from "./authenticateAccessToken";
import { getUserFromToken } from "./getUserFromToken";
import { uploadImage, deleteImage } from "./cloudinaryUpload";

// ============================================================
// PATCH /api/profile — edit own profile details
// multipart/form-data:
//   fullname, username, gender, dp (file),
//   location_source, display_name, latitude, longitude
// ============================================================
export default async function handleProfilePatch(request) {
  const auth = await authenticateAccessToken(request);
  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  let connection;
  let uploadedImage = null;
  let oldDpUrl = null;

  try {
    const loggedInUser = await getUserFromToken();
    const loggedInUserId = loggedInUser?.userId;

    if (!loggedInUserId) {
      return NextResponse.json(
        { success: false, message: "Unable to identify logged-in user" },
        { status: 401 }
      );
    }

    connection = await db.getConnection();
    await connection.beginTransaction();

    const [currentRows] = await connection.execute(
      `SELECT id, username, dp, username_changed_at
         FROM users WHERE id = ? LIMIT 1 FOR UPDATE`,
      [loggedInUserId]
    );

    if (currentRows.length === 0) {
      await connection.rollback();
      return NextResponse.json(
        { success: false, message: "User not found" },
        { status: 404 }
      );
    }

    const currentUser = currentRows[0];
    const formData = await request.formData();

    const readField = (key) => {
      if (!formData.has(key)) return null;
      const value = formData.get(key);
      if (value === null) return null;
      return String(value).trim();
    };

    const fullname = readField("fullname");
    const username = readField("username");
    const gender = readField("gender");
    const locationSource = readField("location_source");
    const displayName = readField("display_name");
    const latitudeRaw = readField("latitude");
    const longitudeRaw = readField("longitude");

    // ---------------- validation ----------------
    if (fullname !== null) {
      if (!/^[A-Za-z]+(?:\s+[A-Za-z]+)*$/.test(fullname)) {
        await connection.rollback();
        return NextResponse.json(
          {
            success: false,
            message: "Full name may only contain letters and spaces",
          },
          { status: 400 }
        );
      }
    }

    if (username !== null && username !== "") {
      if (!/^[A-Za-z0-9]{3,30}$/.test(username)) {
        await connection.rollback();
        return NextResponse.json(
          {
            success: false,
            message:
              "Username must be at least 3 characters and contain only letters and numbers",
          },
          { status: 400 }
        );
      }
    }

    if (gender !== null && !["Male", "Female"].includes(gender)) {
      await connection.rollback();
      return NextResponse.json(
        { success: false, message: "Gender must be Male or Female" },
        { status: 400 }
      );
    }

    // ---------------- username (30 day cooldown) ----------------
    const newUsername = username && username !== "" ? username : null;
    const usernameChanged =
      newUsername !== null && newUsername !== currentUser.username;

    if (usernameChanged) {
      const [usernameResult] = await connection.execute(
        `UPDATE users
            SET username = ?, username_changed_at = NOW()
          WHERE id = ?
            AND (
              username_changed_at IS NULL
              OR username_changed_at <= NOW() - INTERVAL 30 DAY
            )`,
        [newUsername, loggedInUserId]
      );

      if (usernameResult.affectedRows === 0) {
        await connection.rollback();

        const [lockRows] = await db.execute(
          `SELECT DATE_ADD(username_changed_at, INTERVAL 30 DAY) AS next_change_at
             FROM users WHERE id = ? LIMIT 1`,
          [loggedInUserId]
        );

        return NextResponse.json(
          {
            success: false,
            code: "USERNAME_COOLDOWN",
            message: "You can change your username only once every 30 days",
            nextChangeAt: lockRows[0]?.next_change_at || null,
          },
          { status: 403 }
        );
      }
    }

    // ---------------- other user columns ----------------
    const sets = [];
    const params = [];

    if (fullname !== null) {
      sets.push("fullname = ?");
      params.push(fullname);
    }

    if (gender !== null) {
      sets.push("gender = ?");
      params.push(gender);
    }

    const dpFile = formData.get("dp");
    const hasNewDp = dpFile instanceof File && dpFile.size > 0;

    if (hasNewDp) {
      uploadedImage = await uploadImage(dpFile, { folder: "profiles" });
      oldDpUrl = currentUser.dp || null;
      sets.push("dp = ?");
      params.push(uploadedImage.url);
    }

    if (sets.length > 0) {
      await connection.execute(
        `UPDATE users SET ${sets.join(", ")} WHERE id = ?`,
        [...params, loggedInUserId]
      );
    }

    // ---------------- location (update or insert) ----------------
    if (latitudeRaw !== null && longitudeRaw !== null) {
      const latitude = Number(latitudeRaw);
      const longitude = Number(longitudeRaw);

      if (
        !Number.isFinite(latitude) ||
        !Number.isFinite(longitude) ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180
      ) {
        await connection.rollback();
        return NextResponse.json(
          { success: false, message: "Invalid location coordinates" },
          { status: 400 }
        );
      }

      const source = ["gps", "manual"].includes(locationSource)
        ? locationSource
        : "manual";
      const name = displayName || "Current location";

      const [locationRows] = await connection.execute(
        `SELECT id FROM user_locations WHERE user_id = ? LIMIT 1`,
        [loggedInUserId]
      );

      if (locationRows.length > 0) {
        await connection.execute(
          `UPDATE user_locations
              SET latitude = ?, longitude = ?, location_source = ?,
                  display_name = ?, updated_at = NOW()
            WHERE user_id = ?`,
          [latitude, longitude, source, name, loggedInUserId]
        );
      } else {
        await connection.execute(
          `INSERT INTO user_locations
             (user_id, latitude, longitude, location_source, display_name)
           VALUES (?, ?, ?, ?, ?)`,
          [loggedInUserId, latitude, longitude, source, name]
        );
      }
    }

    await connection.commit();

    // Old profile image is only removed after the DB write succeeded.
    if (uploadedImage && oldDpUrl) {
      await deleteImage({ url: oldDpUrl });
    }

    const [updatedRows] = await db.execute(
      `SELECT id, username, fullname, gender, dob, dp, email,
              username_changed_at,
              DATE_ADD(username_changed_at, INTERVAL 30 DAY) AS next_change_at,
              CASE
                WHEN username_changed_at IS NOT NULL
                  AND username_changed_at > NOW() - INTERVAL 30 DAY
                THEN 1 ELSE 0
              END AS username_change_locked
         FROM users WHERE id = ? LIMIT 1`,
      [loggedInUserId]
    );

    const updatedUser = updatedRows[0];

    const response = NextResponse.json(
      {
        success: true,
        message: "Profile updated successfully",
        usernameChanged,
        user: {
          id: updatedUser.id,
          username: updatedUser.username,
          fullName: updatedUser.fullname,
          email: updatedUser.email,
          gender: updatedUser.gender,
          dob: updatedUser.dob,
          image: updatedUser.dp,
          usernameChangedAt: updatedUser.username_changed_at || null,
          usernameNextChangeAt: updatedUser.username_change_locked
            ? updatedUser.next_change_at
            : null,
          usernameChangeLocked: Boolean(updatedUser.username_change_locked),
        },
      },
      { status: 200 }
    );

    // Re-issue the JWT cookie whenever the username changed.
    if (usernameChanged) {
      const accessToken = jwt.sign(
        {
          userId: updatedUser.id,
          username: updatedUser.username,
        },
        process.env.ACCESS_TOKEN_SECRET,
        { expiresIn: process.env.ACCESS_TOKEN_EXPIRATION }
      );

      response.cookies.set("accessToken", accessToken, {
        httpOnly: true,
        secure: process.env.NODE_ENV === "production",
        sameSite: process.env.NODE_ENV === "production" ? "none" : "lax",
        maxAge: ms(process.env.ACCESS_TOKEN_EXPIRATION),
      });
    }

    return response;
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Rollback error:", rollbackError);
      }
    }

    console.error("Update profile error:", error);

    if (uploadedImage) {
      await deleteImage({ publicId: uploadedImage.publicId });
    }

    if (error.code === "ER_DUP_ENTRY") {
      return NextResponse.json(
        { success: false, message: "Username is already taken" },
        { status: 409 }
      );
    }

    return NextResponse.json(
      { success: false, message: error.message || "Failed to update profile" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}
