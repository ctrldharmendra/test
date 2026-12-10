import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";

// POST /api/friends/respond { friendshipId, action: "accept" | "reject" }
export async function POST(request) {
  const auth = await authenticateAccessToken(request);
  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  let connection;

  try {
    const loggedInUser = await getUserFromToken();
    const loggedInUserId = loggedInUser?.userId;

    if (!loggedInUserId) {
      return NextResponse.json(
        { success: false, message: "Unable to identify logged-in user" },
        { status: 401 }
      );
    }

    const body = await request.json();
    const friendshipId = Number(body?.friendshipId);
    const action = String(body?.action || "").toLowerCase();

    if (!Number.isInteger(friendshipId)) {
      return NextResponse.json(
        { success: false, message: "Invalid friendshipId" },
        { status: 400 }
      );
    }

    if (!["accept", "reject"].includes(action)) {
      return NextResponse.json(
        { success: false, message: "Action must be accept or reject" },
        { status: 400 }
      );
    }

    const nextStatus = action === "accept" ? "accepted" : "rejected";

    connection = await db.getConnection();
    await connection.beginTransaction();

    const [updateResult] = await connection.execute(
      `UPDATE friendships
          SET status = ?, responded_at = NOW()
        WHERE id = ? AND addressee_id = ? AND status = 'pending'`,
      [nextStatus, friendshipId, loggedInUserId]
    );

    if (updateResult.affectedRows === 0) {
      await connection.rollback();

      const [rows] = await db.execute(
        `SELECT id, requester_id, addressee_id, status
           FROM friendships WHERE id = ? LIMIT 1`,
        [friendshipId]
      );

      if (rows.length === 0) {
        return NextResponse.json(
          { success: false, message: "Friend request not found" },
          { status: 404 }
        );
      }

      if (Number(rows[0].addressee_id) !== Number(loggedInUserId)) {
        return NextResponse.json(
          { success: false, message: "Not allowed" },
          { status: 403 }
        );
      }

      return NextResponse.json(
        {
          success: false,
          code: "ALREADY_RESPONDED",
          message: "This request has already been answered",
          status: rows[0].status,
        },
        { status: 409 }
      );
    }

    const [friendshipRows] = await connection.execute(
      `SELECT requester_id, addressee_id FROM friendships WHERE id = ? LIMIT 1`,
      [friendshipId]
    );
    const requesterId = friendshipRows[0].requester_id;

    const notificationType =
      nextStatus === "accepted" ? "friend_accepted" : "friend_rejected";

    await connection.execute(
      `INSERT INTO notifications
         (recipient_id, actor_id, type, post_id, is_seen, is_read, friendship_id)
       VALUES (?, ?, ?, NULL, FALSE, FALSE, ?)`,
      [requesterId, loggedInUserId, notificationType, friendshipId]
    );

    // The original request notification is now handled.
    await connection.execute(
      `UPDATE notifications
          SET is_read = 1, is_seen = 1
        WHERE recipient_id = ? AND actor_id = ? AND type = 'friend_request'
          AND friendship_id = ?`,
      [loggedInUserId, requesterId, friendshipId]
    );

    await connection.commit();

    // Realtime payloads
    const [actorRows] = await db.execute(
      `SELECT id, username, fullname, dp FROM users WHERE id = ? LIMIT 1`,
      [loggedInUserId]
    );
    const actor = actorRows[0];

    const [countRows] = await db.execute(
      `SELECT COUNT(id) AS count FROM notifications
        WHERE recipient_id = ? AND is_seen = FALSE`,
      [requesterId]
    );

    if (global.io) {
      global.io.to(`user:${requesterId}`).emit("notification:new", {
        type: notificationType,
        actor,
        friendshipId,
        unSeenNotificationCount: Number(countRows[0]?.count || 0),
      });

      global.io.to(`user:${requesterId}`).emit("friend:responded", {
        friendshipId,
        status: nextStatus,
        action,
        respondedBy: Number(loggedInUserId),
        actor,
      });

      global.io.to(`user:${loggedInUserId}`).emit("friend:responded", {
        friendshipId,
        status: nextStatus,
        action,
        respondedBy: Number(loggedInUserId),
        actor,
      });
    }

    return NextResponse.json(
      {
        success: true,
        message:
          nextStatus === "accepted"
            ? "Friend request accepted"
            : "Friend request rejected",
        friendship: { friendshipId, status: nextStatus },
      },
      { status: 200 }
    );
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Rollback error:", rollbackError);
      }
    }

    console.error("Friend respond error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to respond" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}
