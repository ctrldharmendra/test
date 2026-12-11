


// --------------------------NEW 
// Load .env.local first (if present), then .env without overriding it.
require("dotenv").config({ path: ".env.local" });
require("dotenv").config();
const { uploadBase64OrUriToCloudinary } = require("./src/lib/cloudinaryUpload");

const crypto = require("crypto");
const path = require("path");
const { unlink } = require("fs/promises");
const { createServer } = require("http");
const { parse } = require("url");
const { Server } = require("socket.io");
const next = require("next");

const dev = process.env.NODE_ENV !== "production";
const hostname = "localhost";
const port = process.env.PORT || 3000;

const app = next({ dev, hostname, port });
const handle = app.getRequestHandler();

// ONLINE USERS — module-level, single source of truth
const onlineUsers = new Map(); // userId -> Set of socket ids


// LAZY DB LOADER (db.js is ESM, server.js is CommonJS)

let dbPromise = null;
function getDb() {
  if (!dbPromise) {
    dbPromise = import("./src/lib/db.js").then((mod) => mod.default);
  }
  return dbPromise;
}

app.prepare().then(() => {
  // const server = createServer((req, res) => {
  //   const parsedUrl = parse(req.url, true);
  //   handle(req, res, parsedUrl);
  // });
const server = createServer((req, res) => {
  // Allow all CORS origins
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader(
    "Access-Control-Allow-Methods",
    "GET, POST, PUT, PATCH, DELETE, OPTIONS"
  );
  res.setHeader(
    "Access-Control-Allow-Headers",
    "Content-Type, Authorization"
  );

  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }

  const parsedUrl = parse(req.url, true);
  handle(req, res, parsedUrl);
});

  const io = new Server(server, {
    path: "/api/socket_io",
  });

  global.io = io;
  global.onlineUsers = onlineUsers;

  io.on("connection", (socket) => {
    let currentUserId = null;

    console.log("Socket connected:", socket.id);


    // REGISTER — user identifies themselves after connecting
    socket.on("register", (userId) => {
      currentUserId = Number(userId);
      socket.join(`user:${currentUserId}`);
      console.log(`User ${currentUserId} joined the room`);

      if (!onlineUsers.has(currentUserId)) {
        onlineUsers.set(currentUserId, new Set());
      }
      onlineUsers.get(currentUserId).add(socket.id);

      // sabko poori updated online list bhejo (self-healing sync)
      io.emit("online-users:snapshot", Array.from(onlineUsers.keys()));

      if (onlineUsers.get(currentUserId).size === 1) {
        broadcastOnlineStatus(io, currentUserId, true);
      }
            markDeliveredForUser(io, currentUserId);
            flushEphemeralForUser(io, currentUserId);
    });


    // CONVERSATION JOIN — for typing indicators scoped to a chat
    socket.on("conversation:join", (conversationId) => {
      socket.join(`conversation:${conversationId}`);
    });

    socket.on("conversation:leave", (conversationId) => {
      socket.leave(`conversation:${conversationId}`);
    });


    // MESSAGE: SEND
    // socket.on("message:send", async ({ conversationId, type, content, imageUrl, replyToMessageId, tempId, clientMessageId }) => {
    //   try {
    //     if (!currentUserId) return;

    //     const convId = Number(conversationId);
    //     const isText = type === "text";
    //     const isImage = type === "image";

    //     if (!Number.isInteger(convId) || (!isText && !isImage) ||
    //         (isText && !String(content || "").trim()) || (isImage && !imageUrl)) {
    //       socket.emit("message:error", { tempId, message: "Invalid message" });
    //       return;
    //     }

    //     const db = await getDb();

    //     // Participants + conversation mode in one lookup.
    //     const [rows] = await db.execute(
    //       `SELECT cp.user_id, c.disappear_mode
    //          FROM conversation_participants cp
    //          INNER JOIN conversations c ON c.id = cp.conversation_id
    //         WHERE cp.conversation_id = ?`,
    //       [convId]
    //     );

    //     if (!rows.some((p) => Number(p.user_id) === currentUserId)) {
    //       socket.emit("message:error", { tempId, message: "Not allowed" });
    //       return;
    //     }

    //     const recipientId = rows.find(
    //       (p) => Number(p.user_id) !== currentUserId
    //     )?.user_id;

    //     if (!recipientId) {
    //       socket.emit("message:error", { tempId, message: "Not allowed" });
    //       return;
    //     }

    //     const mode = rows[0]?.disappear_mode || "off";

    //     // Friend gate: private users can only be messaged by accepted friends
    //     // (or by someone they already messaged first in this conversation).
    //     const { canMessage } = await import("./src/lib/privacy.js");
    //     const gate = await canMessage(currentUserId, recipientId, convId);
    //     if (!gate.allowed) {
    //       socket.emit("message:error", {
    //         tempId,
    //         message: gate.message,
    //         code: gate.code || null,
    //       });
    //       return;
    //     }

    //     // Sender details ride along so a backgrounded mobile client can show a
    //     // meaningful system notification (and open the right chat on tap).
    //     const [senderRows] = await db.execute(
    //       `SELECT fullname, username, dp FROM users WHERE id = ?`,
    //       [currentUserId]
    //     );
    //     const sender = senderRows[0] || {};

    //     // ---------------- no_store mode ----------------
    //     if (mode === "no_store") {
    //       if (isImage) {
    //         socket.emit("message:error", {
    //           tempId,
    //           message: "Images cannot be sent when messages are not saved",
    //         });
    //         return;
    //       }

    //       const text = String(content || "").slice(0, 4000);
    //       const cmid =
    //         clientMessageId && String(clientMessageId).trim()
    //           ? String(clientMessageId).trim()
    //           : crypto.randomUUID();

    //       await db.execute(
    //         `INSERT INTO ephemeral_pending_messages
    //            (client_message_id, conversation_id, sender_id, recipient_id,
    //             message_type, content, image_url, expires_at)
    //          VALUES (?, ?, ?, ?, 'text', ?, NULL, DATE_ADD(NOW(), INTERVAL 7 DAY))
    //          ON DUPLICATE KEY UPDATE
    //            content = VALUES(content),
    //            image_url = VALUES(image_url)`,
    //         [cmid, convId, currentUserId, recipientId, text]
    //       );

    //       await db.execute(
    //         `UPDATE conversations
    //             SET last_message_at = NOW(),
    //                 last_reaction_message_id = NULL,
    //                 last_reaction_user_id = NULL,
    //                 last_reaction_emoji = NULL,
    //                 last_reaction_at = NULL
    //           WHERE id = ?`,
    //         [convId]
    //       );

    //       const ephemeralPayload = {
    //         id: cmid,
    //         clientMessageId: cmid,
    //         conversationId: convId,
    //         senderId: currentUserId,
    //         type: "text",
    //         content: text,
    //         imageUrl: null,
    //         replyTo: null,
    //         isEdited: false,
    //         isDeleted: false,
    //         reactions: [],
    //         status: "sent",
    //         deliveredAt: null,
    //         createdAt: new Date().toISOString(),
    //         tempId: tempId || null,
    //         ephemeral: true,
    //         expiresInSeconds: null,
    //         senderName: sender.fullname || sender.username || "Someone",
    //         senderUsername: sender.username || "",
    //         senderImage: sender.dp || "",
    //       };

    //       io.to(`user:${currentUserId}`).emit("message:new", ephemeralPayload);
    //       io.to(`user:${recipientId}`).emit("message:new", ephemeralPayload);
    //       return;
    //     }

    //     // ---------------- timed / off modes ----------------
    //     const hours =
    //       mode === "5h" ? 5 : mode === "12h" ? 12 : mode === "24h" ? 24 : null;

    //     const insertParams = [
    //       convId,
    //       currentUserId,
    //       type,
    //       content || null,
    //       imageUrl || null,
    //       replyToMessageId || null,
    //     ];

    //     const [result] = await db.execute(
    //       `INSERT INTO messages
    //          (conversation_id, sender_id, message_type, content, image_url,
    //           reply_to_message_id, expires_at)
    //        VALUES (?, ?, ?, ?, ?, ?, ${
    //          hours ? "DATE_ADD(NOW(), INTERVAL ? HOUR)" : "NULL"
    //        })`,
    //       hours ? [...insertParams, hours] : insertParams
    //     );

    //     await db.execute(
    //       `UPDATE conversations
    //           SET last_message_at = NOW(),
    //               last_reaction_message_id = NULL,
    //               last_reaction_user_id = NULL,
    //               last_reaction_emoji = NULL,
    //               last_reaction_at = NULL
    //         WHERE id = ?`,
    //       [convId]
    //     );

    //     let replyPreview = null;
    //     if (replyToMessageId) {
    //       const [replyRows] = await db.execute(
    //         `SELECT id, sender_id, message_type, content, image_url, is_deleted,
    //                 (expires_at IS NULL OR expires_at > NOW()) AS not_expired
    //            FROM messages
    //           WHERE id = ? AND conversation_id = ?
    //           LIMIT 1`,
    //         [replyToMessageId, convId]
    //       );
    //       if (replyRows.length > 0) {
    //         const r = replyRows[0];
    //         const expired = !Number(r.not_expired);
    //         replyPreview = {
    //           id: r.id,
    //           senderId: r.sender_id,
    //           type: expired ? null : r.message_type,
    //           content: expired || r.is_deleted ? null : r.content,
    //           imageUrl: expired || r.is_deleted ? null : r.image_url,
    //           isDeleted: Boolean(r.is_deleted),
    //           isExpired: expired,
    //         };
    //       }
    //     }

    //     const messagePayload = {
    //       id: result.insertId,
    //       conversationId: convId,
    //       senderId: currentUserId,
    //       type,
    //       content: content || null,
    //       imageUrl: imageUrl || null,
    //       replyTo: replyPreview,
    //       isEdited: false,
    //       isDeleted: false,
    //       reactions: [],
    //       status: "sent",
    //       deliveredAt: null,
    //       createdAt: new Date().toISOString(),
    //       tempId: tempId || null,
    //       ephemeral: false,
    //       expiresInSeconds: hours ? hours * 60 * 60 : null,
    //       senderName: sender.fullname || sender.username || "Someone",
    //       senderUsername: sender.username || "",
    //       senderImage: sender.dp || "",
    //     };

    //     // 1) Sender first (all tabs) so the optimistic message adopts the real id.
    //     io.to(`user:${currentUserId}`).emit("message:new", messagePayload);

    //     // 2) Then the receiver.
    //     io.to(`user:${recipientId}`).emit("message:new", messagePayload);

    //     const [unreadRows] = await db.execute(
    //       `
    //         SELECT COUNT(*) AS count FROM messages m
    //         INNER JOIN conversation_participants cp
    //           ON cp.conversation_id = m.conversation_id AND cp.user_id = ?
    //         WHERE m.sender_id != ?
    //           AND (m.expires_at IS NULL OR m.expires_at > NOW())
    //           AND (cp.last_read_message_id IS NULL OR m.id > cp.last_read_message_id)
    //       `,
    //       [recipientId, recipientId]
    //     );

    //     io.to(`user:${recipientId}`).emit("unread:count-updated", {
    //       totalUnreadCount: Number(unreadRows[0].count),
    //     });
    //   } catch (error) {
    //     console.error("message:send error:", error);
    //     socket.emit("message:error", { tempId, message: "Failed to send message" });
    //   }
    // });

    // MESSAGE: SEND
    socket.on("message:send", async ({ conversationId, type, content, imageUrl, replyToMessageId, tempId, clientMessageId }) => {
      try {
        if (!currentUserId) return;

        const convId = Number(conversationId);
        const isText = type === "text";
        const isImage = type === "image";

        if (!Number.isInteger(convId) || (!isText && !isImage) ||
            (isText && !String(content || "").trim()) || (isImage && !imageUrl)) {
          socket.emit("message:error", { tempId, message: "Invalid message" });
          return;
        }

        const db = await getDb();

        // Participants + conversation mode in one lookup.
        const [rows] = await db.execute(
          `SELECT cp.user_id, c.disappear_mode
             FROM conversation_participants cp
             INNER JOIN conversations c ON c.id = cp.conversation_id
            WHERE cp.conversation_id = ?`,
          [convId]
        );

        if (!rows.some((p) => Number(p.user_id) === currentUserId)) {
          socket.emit("message:error", { tempId, message: "Not allowed" });
          return;
        }

        const recipientId = rows.find(
          (p) => Number(p.user_id) !== currentUserId
        )?.user_id;

        if (!recipientId) {
          socket.emit("message:error", { tempId, message: "Not allowed" });
          return;
        }

        const mode = rows[0]?.disappear_mode || "off";

        // Friend gate
        const { canMessage } = await import("./src/lib/privacy.js");
        const gate = await canMessage(currentUserId, recipientId, convId);
        if (!gate.allowed) {
          socket.emit("message:error", {
            tempId,
            message: gate.message,
            code: gate.code || null,
          });
          return;
        }

        // Sender details
        const [senderRows] = await db.execute(
          `SELECT fullname, username, dp FROM users WHERE id = ?`,
          [currentUserId]
        );
        const sender = senderRows[0] || {};

        // ---------------- no_store mode ----------------
        if (mode === "no_store") {
          if (isImage) {
            socket.emit("message:error", {
              tempId,
              message: "Images cannot be sent when messages are not saved",
            });
            return;
          }

          const text = String(content || "").slice(0, 4000);
          const cmid =
            clientMessageId && String(clientMessageId).trim()
              ? String(clientMessageId).trim()
              : crypto.randomUUID();

          await db.execute(
            `INSERT INTO ephemeral_pending_messages
               (client_message_id, conversation_id, sender_id, recipient_id,
                message_type, content, image_url, expires_at)
             VALUES (?, ?, ?, ?, 'text', ?, NULL, DATE_ADD(NOW(), INTERVAL 7 DAY))
             ON DUPLICATE KEY UPDATE
               content = VALUES(content),
               image_url = VALUES(image_url)`,
            [cmid, convId, currentUserId, recipientId, text]
          );

          await db.execute(
            `UPDATE conversations
                SET last_message_at = NOW(),
                    last_reaction_message_id = NULL,
                    last_reaction_user_id = NULL,
                    last_reaction_emoji = NULL,
                    last_reaction_at = NULL
              WHERE id = ?`,
            [convId]
          );

          const ephemeralPayload = {
            id: cmid,
            clientMessageId: cmid,
            conversationId: convId,
            senderId: currentUserId,
            type: "text",
            content: text,
            imageUrl: null,
            replyTo: null,
            isEdited: false,
            isDeleted: false,
            reactions: [],
            status: "sent",
            deliveredAt: null,
            createdAt: new Date().toISOString(),
            tempId: tempId || null,
            ephemeral: true,
            expiresInSeconds: null,
            senderName: sender.fullname || sender.username || "Someone",
            senderUsername: sender.username || "",
            senderImage: sender.dp || "",
          };

          io.to(`user:${currentUserId}`).emit("message:new", ephemeralPayload);
          io.to(`user:${recipientId}`).emit("message:new", ephemeralPayload);
          return;
        }

        // ---------------- Resolve Cloudinary URL if image ----------------
        let finalImageUrl = null;

        if (isImage) {
          const isBuffer =
            Buffer.isBuffer(imageUrl) || imageUrl instanceof Uint8Array;
          const isString = typeof imageUrl === "string" && imageUrl.trim().length > 0;

          if (isString && imageUrl.trim().startsWith("https://")) {
            finalImageUrl = imageUrl.trim();
          } else if (
            isBuffer ||
            (isString &&
              !imageUrl.trim().startsWith("/") &&
              !imageUrl.trim().startsWith("file://") &&
              !imageUrl.trim().startsWith("content://"))
          ) {
            const uploaded = await uploadBase64OrUriToCloudinary(imageUrl, {
              folder: "messages",
            });
            finalImageUrl = uploaded.url;
          } else {
            socket.emit("message:error", {
              tempId,
              message: "Invalid image format",
            });
            return;
          }
        }

        // ---------------- timed / off modes ----------------
        const hours =
          mode === "5h" ? 5 : mode === "12h" ? 12 : mode === "24h" ? 24 : null;

        const insertParams = [
          convId,
          currentUserId,
          type,
          content || null,
          finalImageUrl,
          replyToMessageId || null,
        ];

        const [result] = await db.execute(
          `INSERT INTO messages
             (conversation_id, sender_id, message_type, content, image_url,
              reply_to_message_id, expires_at)
           VALUES (?, ?, ?, ?, ?, ?, ${
             hours ? "DATE_ADD(NOW(), INTERVAL ? HOUR)" : "NULL"
           })`,
          hours ? [...insertParams, hours] : insertParams
        );

        await db.execute(
          `UPDATE conversations
              SET last_message_at = NOW(),
                  last_reaction_message_id = NULL,
                  last_reaction_user_id = NULL,
                  last_reaction_emoji = NULL,
                  last_reaction_at = NULL
            WHERE id = ?`,
          [convId]
        );

        let replyPreview = null;
        if (replyToMessageId) {
          const [replyRows] = await db.execute(
            `SELECT id, sender_id, message_type, content, image_url, is_deleted,
                    (expires_at IS NULL OR expires_at > NOW()) AS not_expired
               FROM messages
              WHERE id = ? AND conversation_id = ?
              LIMIT 1`,
            [replyToMessageId, convId]
          );
          if (replyRows.length > 0) {
            const r = replyRows[0];
            const expired = !Number(r.not_expired);
            replyPreview = {
              id: r.id,
              senderId: r.sender_id,
              type: expired ? null : r.message_type,
              content: expired || r.is_deleted ? null : r.content,
              imageUrl: expired || r.is_deleted ? null : r.image_url,
              isDeleted: Boolean(r.is_deleted),
              isExpired: expired,
            };
          }
        }

        const messagePayload = {
          id: result.insertId,
          conversationId: convId,
          senderId: currentUserId,
          type,
          content: content || null,
          imageUrl: finalImageUrl,
          replyTo: replyPreview,
          isEdited: false,
          isDeleted: false,
          reactions: [],
          status: "sent",
          deliveredAt: null,
          createdAt: new Date().toISOString(),
          tempId: tempId || null,
          ephemeral: false,
          expiresInSeconds: hours ? hours * 60 * 60 : null,
          senderName: sender.fullname || sender.username || "Someone",
          senderUsername: sender.username || "",
          senderImage: sender.dp || "",
        };

        // 1) Sender first (all tabs) so the optimistic message adopts the real id.
        io.to(`user:${currentUserId}`).emit("message:new", messagePayload);

        // 2) Then the receiver.
        io.to(`user:${recipientId}`).emit("message:new", messagePayload);

        const [unreadRows] = await db.execute(
          `
            SELECT COUNT(*) AS count FROM messages m
            INNER JOIN conversation_participants cp
              ON cp.conversation_id = m.conversation_id AND cp.user_id = ?
            WHERE m.sender_id != ?
              AND (m.expires_at IS NULL OR m.expires_at > NOW())
              AND (cp.last_read_message_id IS NULL OR m.id > cp.last_read_message_id)
          `,
          [recipientId, recipientId]
        );

        io.to(`user:${recipientId}`).emit("unread:count-updated", {
          totalUnreadCount: Number(unreadRows[0].count),
        });
      } catch (error) {
        console.error("message:send error:", error);
        socket.emit("message:error", { tempId, message: "Failed to send message" });
      }
    });
// MESSAGE : DELIVERED 
      socket.on("message:ack-delivered", async ({ conversationId, messageId }) => {
      try {
        if (!currentUserId) return;

        const convId = Number(conversationId);
        const msgId = Number(messageId);
        if (!Number.isInteger(convId) || !Number.isInteger(msgId)) return;

        const db = await getDb();

        // message isi user ke liye hona chahiye (participant ho, aur sender na ho)
        const [rows] = await db.execute(
          `
            SELECT m.sender_id
            FROM messages m
            INNER JOIN conversation_participants cp
              ON cp.conversation_id = m.conversation_id AND cp.user_id = ?
            WHERE m.id = ? AND m.conversation_id = ? AND m.sender_id != ?
            LIMIT 1
          `,
          [currentUserId, msgId, convId, currentUserId]
        );

        if (rows.length === 0) return;
        const senderId = rows[0].sender_id;

        const [result] = await db.execute(
          `
            UPDATE messages
            SET delivered_at = NOW()
            WHERE conversation_id = ? AND sender_id = ? AND id <= ? AND delivered_at IS NULL
          `,
          [convId, senderId, msgId]
        );

        if (result.affectedRows === 0) return; // pehle se delivered, dobara emit nahi

        io.to(`user:${senderId}`).emit("message:delivered", {
          conversationId: convId,
          senderId,
          upToMessageId: msgId,
        });
      } catch (error) {
        console.error("message:ack-delivered error:", error);
      }
    });

    // MESSAGE : READ 
        socket.on("message:read", async ({ conversationId, lastMessageId }) => {
      try {
        if (!currentUserId) return;

        const convId = Number(conversationId);
        const lastId = Number(lastMessageId);
        if (!Number.isInteger(convId) || !Number.isInteger(lastId)) return;

        const db = await getDb();

        const [cp] = await db.execute(
          `SELECT last_read_message_id FROM conversation_participants WHERE conversation_id = ? AND user_id = ? LIMIT 1`,
          [convId, currentUserId]
        );
        if (cp.length === 0) return;

        const [msg] = await db.execute(
          `SELECT id FROM messages WHERE id = ? AND conversation_id = ? LIMIT 1`,
          [lastId, convId]
        );
        if (msg.length === 0) return;

        const prevRead = cp[0].last_read_message_id;
        const advanced = prevRead === null || lastId > Number(prevRead);

        if (advanced) {
          // sirf aage badhne wala update (peeche kabhi nahi jaata)
          await db.execute(
            `
              UPDATE conversation_participants
              SET last_read_message_id = ?
              WHERE conversation_id = ? AND user_id = ?
                AND (last_read_message_id IS NULL OR last_read_message_id < ?)
            `,
            [lastId, convId, currentUserId, lastId]
          );

          // read ka matlab delivered bhi
          await db.execute(
            `
              UPDATE messages SET delivered_at = NOW()
              WHERE conversation_id = ? AND sender_id != ? AND id <= ? AND delivered_at IS NULL
            `,
            [convId, currentUserId, lastId]
          );

          const [others] = await db.execute(
            `SELECT user_id FROM conversation_participants WHERE conversation_id = ? AND user_id != ?`,
            [convId, currentUserId]
          );

          for (const o of others) {
            io.to(`user:${o.user_id}`).emit("message:seen", {
              conversationId: convId,
              readByUserId: currentUserId,
              lastReadMessageId: lastId,
            });
          }
        }

        // unread badge refresh (reader ke saare tabs me)
        const [unreadRows] = await db.execute(
          `
            SELECT COUNT(*) AS count FROM messages m
            INNER JOIN conversation_participants cp
              ON cp.conversation_id = m.conversation_id AND cp.user_id = ?
            WHERE m.sender_id != ?
              AND (m.expires_at IS NULL OR m.expires_at > NOW())
              AND (cp.last_read_message_id IS NULL OR m.id > cp.last_read_message_id)
          `,
          [currentUserId, currentUserId]
        );

        io.to(`user:${currentUserId}`).emit("unread:count-updated", {
          totalUnreadCount: Number(unreadRows[0].count),
        });
      } catch (error) {
        console.error("message:read error:", error);
      }
    });
    // MESSAGE: EDIT
    socket.on("message:edit", async ({ messageId, newContent }) => {
      try {
        if (!currentUserId) return;
        const db = await getDb();

        const [result] = await db.execute(
          `UPDATE messages SET content = ?, is_edited = TRUE WHERE id = ? AND sender_id = ? AND is_deleted = FALSE`,
          [newContent, messageId, currentUserId]
        );

        if (result.affectedRows === 0) return;

        const [msgRows] = await db.execute(
          `SELECT conversation_id FROM messages WHERE id = ?`,
          [messageId]
        );

        const [participants] = await db.execute(
          `SELECT user_id FROM conversation_participants WHERE conversation_id = ? AND user_id != ?`,
          [msgRows[0].conversation_id, currentUserId]
        );

        const recipientId = participants[0]?.user_id;
        if (recipientId) {
          io.to(`user:${recipientId}`).emit("message:edited", {
            messageId,
            newContent,
            isEdited: true,
          });
        }

        // sender ko bhi confirm bhejo (multi-device sync)
        socket.emit("message:edited", { messageId, newContent, isEdited: true });
      } catch (error) {
        console.error("message:edit error:", error);
      }
    });


    // MESSAGE: DELETE FOR EVERYONE
    socket.on("message:delete", async ({ messageId }) => {
      try {
        if (!currentUserId) return;
        const db = await getDb();

        const [result] = await db.execute(
          `UPDATE messages SET is_deleted = TRUE, content = NULL, image_url = NULL WHERE id = ? AND sender_id = ?`,
          [messageId, currentUserId]
        );

        if (result.affectedRows === 0) return;

        const [msgRows] = await db.execute(
          `SELECT conversation_id FROM messages WHERE id = ?`,
          [messageId]
        );

        const [participants] = await db.execute(
          `SELECT user_id FROM conversation_participants WHERE conversation_id = ? AND user_id != ?`,
          [msgRows[0].conversation_id, currentUserId]
        );

        const recipientId = participants[0]?.user_id;
        if (recipientId) {
          io.to(`user:${recipientId}`).emit("message:deleted", { messageId });
        }

        socket.emit("message:deleted", { messageId });
      } catch (error) {
        console.error("message:delete error:", error);
      }
    });

    // MESSAGE: REACT (toggle — same emoji dobara = remove)
socket.on("message:react", async ({ messageId, emoji }) => {
  try {
    if (!currentUserId) return;
    const db = await getDb();

    const [msgRows] = await db.execute(
      `SELECT sender_id, conversation_id, message_type, content, is_deleted
         FROM messages
        WHERE id = ? AND (expires_at IS NULL OR expires_at > NOW())`,
      [messageId]
    );
    if (msgRows.length === 0) return;

    const msg = msgRows[0];
    if (msg.is_deleted) return;

    const conversationId = msg.conversation_id;

    // sirf is conversation ke participants hi react kar sakte hai
    const [participants] = await db.execute(
      `SELECT user_id FROM conversation_participants WHERE conversation_id = ?`,
      [conversationId]
    );
    if (!participants.some((p) => p.user_id === currentUserId)) return;

    // toggle logic (pehle jaisa)
    const [existing] = await db.execute(
      `SELECT id, emoji FROM message_reactions WHERE message_id = ? AND user_id = ?`,
      [messageId, currentUserId]
    );

    let action;

    if (existing.length > 0 && existing[0].emoji === emoji) {
      await db.execute(`DELETE FROM message_reactions WHERE id = ?`, [existing[0].id]);
      action = "removed";
    } else {
      await db.execute(
        `
          INSERT INTO message_reactions (message_id, user_id, emoji)
          VALUES (?, ?, ?)
          ON DUPLICATE KEY UPDATE emoji = VALUES(emoji)
        `,
        [messageId, currentUserId, emoji]
      );
      action = "added";
    }

    // conversation ki "last reaction" update karo
    if (action === "added") {
      await db.execute(
        `
          UPDATE conversations
          SET last_reaction_message_id = ?,
              last_reaction_user_id = ?,
              last_reaction_emoji = ?,
              last_reaction_at = NOW(),
              last_message_at = NOW()
          WHERE id = ?
        `,
        [messageId, currentUserId, emoji, conversationId]
      );
    } else {
      // sirf tab clear karo jab wahi reaction last tha
      await db.execute(
        `
          UPDATE conversations
          SET last_reaction_message_id = NULL,
              last_reaction_user_id = NULL,
              last_reaction_emoji = NULL,
              last_reaction_at = NULL
          WHERE id = ?
            AND last_reaction_message_id = ?
            AND last_reaction_user_id = ?
        `,
        [conversationId, messageId, currentUserId]
      );
    }

    const [reactorRows] = await db.execute(
      `SELECT fullname, username FROM users WHERE id = ?`,
      [currentUserId]
    );
    const reactor = reactorRows[0];

    const messageSnippet =
      msg.message_type === "image" ? "📷 Photo" : (msg.content || "").slice(0, 40);

    const reactionPayload = {
      messageId,
      userId: currentUserId,
      emoji: action === "removed" ? null : emoji,
      action,
      // Lets clients label the reaction with who reacted instead of an emoji
      // floating on its own.
      username: reactor?.username || "",
      fullname: reactor?.fullname || "",
    };

    const listPayload = {
      conversationId,
      messageId,
      messageOwnerId: msg.sender_id,
      reactorId: currentUserId,
      reactorName: reactor?.fullname || reactor?.username || "Someone",
      emoji: action === "removed" ? null : emoji,
      action,
      messageSnippet,
      createdAt: new Date().toISOString(),
    };

    for (const p of participants) {
      io.to(`user:${p.user_id}`).emit("message:reacted", reactionPayload);
      io.to(`user:${p.user_id}`).emit("conversation:reaction-updated", listPayload);
    }
  } catch (error) {
    console.error("message:react error:", error);
  }
});

    // MESSAGE: READ (unread clear + "seen" for sender)
    socket.on("message:read", async ({ conversationId, lastMessageId, clientMessageId }) => {
      try {
        if (!currentUserId) return;

        const convId = Number(conversationId);
        const lastId = Number(lastMessageId);
        if (!Number.isInteger(convId)) return;

        const db = await getDb();

        const [participants] = await db.execute(
          `SELECT user_id FROM conversation_participants WHERE conversation_id = ? AND user_id != ?`,
          [convId, currentUserId]
        );
        const otherUserId = participants[0]?.user_id;

        // Ephemeral messages have no numeric id: the read receipt is
        // socket-only and is never persisted.
        if (!Number.isInteger(lastId)) {
          if (otherUserId && clientMessageId) {
            io.to(`user:${otherUserId}`).emit("message:seen", {
              conversationId: convId,
              readByUserId: currentUserId,
              clientMessageId: String(clientMessageId),
              ephemeral: true,
            });
          }
          return;
        }

        // Only ever move the read-pointer FORWARD. Out-of-order / stale
        // `message:read` events must not rewind it, otherwise already-read
        // messages get counted as unread again.
        await db.execute(
          `UPDATE conversation_participants
           SET last_read_message_id = GREATEST(COALESCE(last_read_message_id, 0), ?)
           WHERE conversation_id = ? AND user_id = ?`,
          [lastId, convId, currentUserId]
        );

        if (otherUserId) {
          io.to(`user:${otherUserId}`).emit("message:seen", {
            conversationId: convId,
            readByUserId: currentUserId,
            lastReadMessageId: lastId,
          });
        }

        // apna khud ka unread count bhi refresh karo (multi-device)
        const [unreadRows] = await db.execute(
          `
            SELECT COUNT(*) AS count FROM messages m
            INNER JOIN conversation_participants cp
              ON cp.conversation_id = m.conversation_id AND cp.user_id = ?
            WHERE m.sender_id != ?
              AND (m.expires_at IS NULL OR m.expires_at > NOW())
              AND (cp.last_read_message_id IS NULL OR m.id > cp.last_read_message_id)
          `,
          [currentUserId, currentUserId]
        );

        socket.emit("unread:count-updated", {
          totalUnreadCount: Number(unreadRows[0].count),
        });
      } catch (error) {
        console.error("message:read error:", error);
      }
    });

    // CONVERSATION: SET DISAPPEARING MESSAGES MODE
    socket.on("conversation:set-disappear", async ({ conversationId, mode }) => {
      try {
        if (!currentUserId) return;

        const convId = Number(conversationId);
        const allowedModes = ["off", "5h", "12h", "24h", "no_store"];

        if (!Number.isInteger(convId) || !allowedModes.includes(mode)) {
          socket.emit("message:error", { message: "Invalid disappearing mode" });
          return;
        }

        const db = await getDb();

        const [participants] = await db.execute(
          `SELECT user_id FROM conversation_participants WHERE conversation_id = ?`,
          [convId]
        );

        if (!participants.some((p) => Number(p.user_id) === currentUserId)) {
          socket.emit("message:error", { message: "Not allowed" });
          return;
        }

        await db.execute(
          `UPDATE conversations
              SET disappear_mode = ?, disappear_set_by = ?, disappear_set_at = NOW()
            WHERE id = ?`,
          [mode, currentUserId, convId]
        );

        const [rows] = await db.execute(
          `SELECT disappear_mode, disappear_set_by, disappear_set_at
             FROM conversations WHERE id = ? LIMIT 1`,
          [convId]
        );

        const payload = {
          conversationId: convId,
          mode: rows[0]?.disappear_mode || mode,
          setBy: rows[0]?.disappear_set_by || currentUserId,
          setAt: rows[0]?.disappear_set_at || null,
        };

        for (const p of participants) {
          io.to(`user:${p.user_id}`).emit(
            "conversation:disappear-updated",
            payload
          );
        }
      } catch (error) {
        console.error("conversation:set-disappear error:", error);
        socket.emit("message:error", {
          message: "Failed to update disappearing mode",
        });
      }
    });

    // MESSAGE: ACK EPHEMERAL (no_store buffer row)
    socket.on("message:ack-ephemeral", async ({ clientMessageId }) => {
      try {
        if (!currentUserId || !clientMessageId) return;

        const db = await getDb();
        const cmid = String(clientMessageId);

        const [rows] = await db.execute(
          `SELECT id, conversation_id, sender_id
             FROM ephemeral_pending_messages
            WHERE client_message_id = ? AND recipient_id = ?
            LIMIT 1`,
          [cmid, currentUserId]
        );

        if (rows.length === 0) return;

        const row = rows[0];

        await db.execute(
          `DELETE FROM ephemeral_pending_messages
            WHERE id = ? AND recipient_id = ?`,
          [row.id, currentUserId]
        );

        io.to(`user:${row.sender_id}`).emit("message:delivered", {
          conversationId: row.conversation_id,
          senderId: row.sender_id,
          clientMessageId: cmid,
          ephemeral: true,
        });
      } catch (error) {
        console.error("message:ack-ephemeral error:", error);
      }
    });

    // TYPING INDICATOR
    socket.on("typing:start", ({ conversationId }) => {
      if (!currentUserId) return;
      socket.to(`conversation:${conversationId}`).emit("typing:update", {
        conversationId,
        userId: currentUserId,
        isTyping: true,
      });
    });

    socket.on("typing:stop", ({ conversationId }) => {
      if (!currentUserId) return;
      socket.to(`conversation:${conversationId}`).emit("typing:update", {
        conversationId,
        userId: currentUserId,
        isTyping: false,
      });
    });

    // ==========================================
    // DISCONNECT
    // ==========================================

    socket.on("disconnect", () => {
      if (!currentUserId) {
        console.log("Unregistered socket disconnect hua:", socket.id);
        return;
      }

      const userSockets = onlineUsers.get(currentUserId);

      if (userSockets) {
        userSockets.delete(socket.id);

        if (userSockets.size === 0) {
          onlineUsers.delete(currentUserId);

          const userIdForTimeout = currentUserId;

          setTimeout(async () => {
            if (!onlineUsers.has(userIdForTimeout)) {
              try {
                const db = await getDb();

                await db.execute(
                  `UPDATE users SET last_seen_at = NOW() WHERE id = ?`,
                  [userIdForTimeout]
                );

                broadcastOnlineStatus(io, userIdForTimeout, false);
                io.emit("online-users:snapshot", Array.from(onlineUsers.keys()));
              } catch (error) {
                console.error("Failed to update last_seen_at:", error);
              }
            }
          }, 10000);
        }
      }

      console.log("User disconnect hua:", socket.id, "userId:", currentUserId);
    });
  });

  // PURGE JOB — expired messages / stale ephemeral buffers, every 10 minutes.
  let purging = false;
  setInterval(async () => {
    if (purging) return;
    purging = true;
    try {
      await purgeExpiredMessages();
    } catch (error) {
      console.error("Purge job error:", error);
    } finally {
      purging = false;
    }
  }, 10 * 60 * 1000);

  server.listen(port, () => {
    console.log(`> Ready on http://${hostname}:${port}`);
    console.log(`> Socket.io listening on path /api/socket_io`);
  });
});


// BROADCAST ONLINE STATUS
async function broadcastOnlineStatus(io, userId, isOnline) {
  try {
    const db = await getDb();

    const [rows] = await db.execute(
      `SELECT is_online_status_visible FROM users WHERE id = ?`,
      [userId]
    );

    if (!rows[0]?.is_online_status_visible) return;

    io.emit("user:status-changed", { userId, isOnline });
  } catch (error) {
    console.error("Failed to broadcast online status:", error);
  }
}


// MARK DELIVERED FOR USER 
async function markDeliveredForUser(io, userId) {
  try {
    const db = await getDb();

    // snapshot: har conversation/sender ka sabse bada pending message id
    const [pending] = await db.execute(
      `
        SELECT m.conversation_id, m.sender_id, MAX(m.id) AS up_to_message_id
        FROM messages m
        INNER JOIN conversation_participants cp
          ON cp.conversation_id = m.conversation_id AND cp.user_id = ?
        WHERE m.sender_id != ? AND m.delivered_at IS NULL
          AND (m.expires_at IS NULL OR m.expires_at > NOW())
        GROUP BY m.conversation_id, m.sender_id
      `,
      [userId, userId]
    );

    for (const row of pending) {
      const upTo = Number(row.up_to_message_id);

      // "id <= snapshot" taaki beech me aaya naya message bina ack ke delivered na ho jaye
      const [result] = await db.execute(
        `
          UPDATE messages
          SET delivered_at = NOW()
          WHERE conversation_id = ? AND sender_id = ? AND id <= ? AND delivered_at IS NULL
        `,
        [row.conversation_id, row.sender_id, upTo]
      );

      if (result.affectedRows > 0) {
        io.to(`user:${row.sender_id}`).emit("message:delivered", {
          conversationId: row.conversation_id,
          senderId: row.sender_id,
          upToMessageId: upTo,
        });
      }
    }
  } catch (error) {
    console.error("markDeliveredForUser error:", error);
  }
}
// FLUSH EPHEMERAL BUFFER FOR A RECONNECTING USER
async function flushEphemeralForUser(io, userId) {
  try {
    const db = await getDb();

    const [rows] = await db.execute(
      `SELECT e.client_message_id, e.conversation_id, e.sender_id,
              e.message_type, e.content, e.image_url, e.created_at,
              u.fullname, u.username, u.dp
         FROM ephemeral_pending_messages e
         INNER JOIN users u ON u.id = e.sender_id
        WHERE e.recipient_id = ?
        ORDER BY e.id ASC`,
      [userId]
    );

    for (const row of rows) {
      io.to(`user:${userId}`).emit("message:new", {
        id: row.client_message_id,
        clientMessageId: row.client_message_id,
        conversationId: row.conversation_id,
        senderId: row.sender_id,
        type: row.message_type,
        content: row.content,
        imageUrl: row.image_url,
        replyTo: null,
        isEdited: false,
        isDeleted: false,
        reactions: [],
        status: "sent",
        deliveredAt: null,
        createdAt: row.created_at,
        tempId: null,
        ephemeral: true,
        expiresInSeconds: null,
        senderName: row.fullname || row.username || "Someone",
        senderUsername: row.username || "",
        senderImage: row.dp || "",
      });
    }
  } catch (error) {
    console.error("flushEphemeralForUser error:", error);
  }
}

// PURGE EXPIRED MESSAGES (expired > 1 hour) AND STALE EPHEMERAL BUFFERS
async function purgeExpiredMessages() {
  const db = await getDb();

  const [expiredImages] = await db.execute(
    `SELECT id, image_url FROM messages
      WHERE expires_at IS NOT NULL
        AND expires_at < NOW() - INTERVAL 1 HOUR
        AND image_url IS NOT NULL`
  );

  for (const row of expiredImages) {
    const url = row.image_url;
    if (typeof url === "string" && url.startsWith("/uploads/")) {
      const filePath = path.join(process.cwd(), "public", url);
      try {
        await unlink(filePath);
      } catch (error) {
        if (error.code !== "ENOENT") {
          console.error("Failed to delete expired message image:", error);
        }
      }
    }
  }

  await db.execute(
    `DELETE FROM messages
      WHERE expires_at IS NOT NULL
        AND expires_at < NOW() - INTERVAL 1 HOUR`
  );

  await db.execute(
    `DELETE FROM ephemeral_pending_messages WHERE expires_at < NOW()`
  );
}
