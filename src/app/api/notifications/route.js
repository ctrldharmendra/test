import authenticateAccessToken from "@/lib/authenticateAccessToken";
import { getUserFromToken } from "@/lib/getUserFromToken";
import db from "@/lib/db";
import { NextResponse } from "next/server";



// get all notifications of loggedin user
export async function GET(request, { params }) {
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


const [notifications] = await db.execute(
  `SELECT
      n.id AS not_id, 
      n.recipient_id AS recipient_id,
      n.actor_id AS actor_id,
      n.type AS type,
      n.post_id AS post_id,
      n.is_seen AS is_seen,
      n.is_read AS is_read,
      n.created_at AS created_at,
      n.friendship_id AS friendship_id,
      f.status AS friendship_status,
      f.re_request_after AS friendship_re_request_after,
        u.id AS user_id,
      u.username AS username,
      u.fullname AS fullname,
      u.dp AS dp,
      u.is_private AS actor_is_private,
      afr.id AS actor_friendship_id,
      COALESCE(ps.hide_dp, 0) AS actor_hide_dp

   FROM notifications n

   INNER JOIN users u
      ON u.id = n.actor_id

   LEFT JOIN friendships f
      ON f.id = n.friendship_id

   LEFT JOIN user_privacy_settings ps
      ON ps.user_id = u.id

   LEFT JOIN friendships afr
      ON afr.user_low_id = LEAST(u.id, ?)
     AND afr.user_high_id = GREATEST(u.id, ?)
     AND afr.status = 'accepted'

   WHERE n.recipient_id = ?

   ORDER BY n.created_at DESC`,
  [loggedInUserId, loggedInUserId, loggedInUserId]
);


    const formattedNotifications = notifications.map((n) => {
      const actorRestricted =
        Number(n.actor_is_private) === 1 && !n.actor_friendship_id;

      return {
        ...n,
        dp:
          actorRestricted && Number(n.actor_hide_dp)
            ? "/default-avatar.png"
            : n.dp,
        friendship: n.friendship_id
          ? {
              id: n.friendship_id,
              status: n.friendship_status,
              reRequestAfter: n.friendship_re_request_after || null,
            }
          : null,
      };
    });

    return NextResponse.json(
      { success: true, notifications: formattedNotifications },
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

    console.error("show all noti:", error);
    return NextResponse.json(
      { success: false, message: error.message || "Failed to toggle like" },
      { status: 500 }
    );
  } finally {
    if (connection) connection.release();
  }
}

