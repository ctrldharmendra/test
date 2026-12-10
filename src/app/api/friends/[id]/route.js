import { NextResponse } from "next/server";
import db from "@/lib/db";
import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";

// DELETE /api/friends/[id] — cancel a sent pending request or unfriend.
export async function DELETE(request, { params }) {
  const auth = await authenticateAccessToken(request);
  if (auth.error) {
    return NextResponse.json(
      { success: false, message: auth.error },
      { status: auth.status }
    );
  }

  try {
    const loggedInUser = await getUserFromToken();
    const loggedInUserId = loggedInUser?.userId;

    if (!loggedInUserId) {
      return NextResponse.json(
        { success: false, message: "Unable to identify logged-in user" },
        { status: 401 }
      );
    }

    const { id } = await params;
    const friendshipId = Number(id);

    if (!Number.isInteger(friendshipId)) {
      return NextResponse.json(
        { success: false, message: "Invalid friendshipId" },
        { status: 400 }
      );
    }

    const [existingRows] = await db.execute(
      `SELECT id, requester_id, addressee_id, status
         FROM friendships WHERE id = ? LIMIT 1`,
      [friendshipId]
    );

    if (existingRows.length === 0) {
      return NextResponse.json(
        { success: false, message: "Friendship not found" },
        { status: 404 }
      );
    }

    const friendship = existingRows[0];
    const isRequester = Number(friendship.requester_id) === Number(loggedInUserId);
    const isAddressee = Number(friendship.addressee_id) === Number(loggedInUserId);

    if (!isRequester && !isAddressee) {
      return NextResponse.json(
        { success: false, message: "Not allowed" },
        { status: 403 }
      );
    }

    // Pending requests can only be cancelled by the requester.
    if (friendship.status === "pending" && !isRequester) {
      return NextResponse.json(
        {
          success: false,
          message: "Only the requester can cancel a pending request",
        },
        { status: 403 }
      );
    }

    const [deleteResult] = await db.execute(
      `DELETE FROM friendships
        WHERE id = ?
          AND (
            (status = 'pending' AND requester_id = ?)
            OR (status IN ('accepted','rejected') AND ? IN (requester_id, addressee_id))
          )`,
      [friendshipId, loggedInUserId, loggedInUserId]
    );

    if (deleteResult.affectedRows === 0) {
      return NextResponse.json(
        { success: false, message: "Could not remove friendship" },
        { status: 409 }
      );
    }

    const otherUserId = isRequester
      ? friendship.addressee_id
      : friendship.requester_id;

    if (global.io) {
      const payload = {
        friendshipId,
        byUserId: Number(loggedInUserId),
      };
      global.io.to(`user:${otherUserId}`).emit("friend:removed", payload);
      global.io.to(`user:${loggedInUserId}`).emit("friend:removed", payload);
    }

    return NextResponse.json(
      { success: true, message: "Removed successfully" },
      { status: 200 }
    );
  } catch (error) {
    console.error("Delete friendship error:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to remove" },
      { status: 500 }
    );
  }
}
