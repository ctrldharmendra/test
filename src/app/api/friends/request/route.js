import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";
import { getFriendship } from "@/lib/privacy";

// POST /api/friends/request { targetUserId }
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
    const targetUserId = Number(body?.targetUserId);

    if (!Number.isInteger(targetUserId)) {
      return NextResponse.json(
        { success: false, message: "Invalid targetUserId" },
        { status: 400 }
      );
    }

    if (targetUserId === Number(loggedInUserId)) {
      return NextResponse.json(
        { success: false, message: "You cannot add yourself" },
        { status: 400 }
      );
    }

    const [targetRows] = await db.execute(
      `SELECT id, is_private FROM users WHERE id = ? LIMIT 1`,
      [targetUserId]
    );

    if (targetRows.length === 0) {
      return NextResponse.json(
        { success: false, message: "User not found" },
        { status: 404 }
      );
    }

    // Friend requests only make sense for private profiles.
    if (Number(targetRows[0].is_private) !== 1) {
      return NextResponse.json(
        {
          success: false,
          message: "This user accepts direct messages",
        },
        { status: 400 }
      );
    }

    const existing = await getFriendship(loggedInUserId, targetUserId);

    if (existing) {
      if (existing.status === "accepted") {
        return NextResponse.json(
          {
            success: false,
            code: "ALREADY_FRIENDS",
            message: "You are already friends",
            friendship: { status: "accepted", friendshipId: existing.id },
          },
          { status: 409 }
        );
      }

      if (existing.status === "pending") {
        const pendingStatus =
          Number(existing.requester_id) === Number(loggedInUserId)
            ? "pending_sent"
            : "pending_received";

        return NextResponse.json(
          {
            success: true,
            message: "Friend request already exists",
            friendship: {
              status: pendingStatus,
              friendshipId: existing.id,
            },
          },
          { status: 200 }
        );
      }

      // rejected -> re-request allowed only after the rejecter's cooldown
    }

    connection = await db.getConnection();
    await connection.beginTransaction();

    let friendshipId;

    if (existing && existing.status === "rejected") {
      const [reRequest] = await connection.execute(
        `UPDATE friendships
            SET requester_id = ?, addressee_id = ?, status = 'pending',
                responded_at = NULL, re_request_after = NULL, created_at = NOW()
          WHERE id = ?
            AND status = 'rejected'
            AND (
              re_request_after IS NULL
              OR re_request_after <= NOW()
            )`,
        [loggedInUserId, targetUserId, existing.id]
      );

      if (reRequest.affectedRows === 0) {
        await connection.rollback();

        const [cooldownRows] = await db.execute(
          `SELECT re_request_after AS next_request_at
             FROM friendships WHERE id = ? LIMIT 1`,
          [existing.id]
        );

        const nextRequestAt = cooldownRows[0]?.next_request_at || null;
        const next = nextRequestAt ? new Date(nextRequestAt) : null;
        const daysRemaining =
          next && !Number.isNaN(next.getTime())
            ? Math.max(0, Math.ceil((next.getTime() - Date.now()) / 86400000))
            : null;

        return NextResponse.json(
          {
            success: false,
            code: "FRIEND_REQUEST_COOLDOWN",
            message: daysRemaining
              ? `You can send another request in ${daysRemaining} day${
                  daysRemaining === 1 ? "" : "s"
                }`
              : "You can send another request later",
            nextRequestAt,
            daysRemaining,
            friendship: {
              status: "rejected",
              friendshipId: existing.id,
              isRequester: Number(existing.requester_id) === Number(loggedInUserId),
              reRequestAfter: nextRequestAt,
              canReRequest: false,
              daysRemaining,
            },
          },
          { status: 403 }
        );
      }

      friendshipId = existing.id;
    } else {
      try {
        const [insertResult] = await connection.execute(
          `INSERT INTO friendships (requester_id, addressee_id)
           VALUES (?, ?)`,
          [loggedInUserId, targetUserId]
        );
        friendshipId = insertResult.insertId;
      } catch (error) {
        if (error.code === "ER_DUP_ENTRY") {
          await connection.rollback();
          const duplicate = await getFriendship(
            loggedInUserId,
            targetUserId
          );
          return NextResponse.json(
            {
              success: true,
              friendship: {
                status:
                  duplicate && Number(duplicate.requester_id) === Number(loggedInUserId)
                    ? "pending_sent"
                    : "pending_received",
                friendshipId: duplicate?.id || null,
                isRequester:
                  Boolean(duplicate) &&
                  Number(duplicate.requester_id) === Number(loggedInUserId),
              },
            },
            { status: 200 }
          );
        }
        throw error;
      }
    }

    await connection.execute(
      `INSERT INTO notifications
         (recipient_id, actor_id, type, post_id, is_seen, is_read, friendship_id)
       VALUES (?, ?, 'friend_request', NULL, FALSE, FALSE, ?)`,
      [targetUserId, loggedInUserId, friendshipId]
    );

    await connection.commit();

    const [actorRows] = await db.execute(
      `SELECT id, username, fullname, dp FROM users WHERE id = ? LIMIT 1`,
      [loggedInUserId]
    );
    const actor = actorRows[0];

    const [countRows] = await db.execute(
      `SELECT COUNT(id) AS count FROM notifications
        WHERE recipient_id = ? AND is_seen = FALSE`,
      [targetUserId]
    );

    if (global.io) {
      global.io.to(`user:${targetUserId}`).emit("notification:new", {
        type: "friend_request",
        actor,
        friendshipId,
        unSeenNotificationCount: Number(countRows[0]?.count || 0),
      });

      global.io.to(`user:${targetUserId}`).emit("friend:request-received", {
        friendshipId,
        requesterId: Number(loggedInUserId),
        requester: actor,
        status: "pending_received",
      });
    }

    return NextResponse.json(
      {
        success: true,
        message: "Friend request sent",
        friendship: { status: "pending_sent", friendshipId, isRequester: true },
      },
      { status: 201 }
    );
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error("Rollback error:", rollbackError);
      }
    }

    console.error("Friend request error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to send request" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}
