ALTER TABLE "GiftTransaction"
  ADD COLUMN "roomId" TEXT;

CREATE TABLE "VipSubscription" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "tier" INTEGER NOT NULL,
  "startsAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "expiresAt" TIMESTAMP(3) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "VipSubscription_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "VipSubscription_tier_check" CHECK ("tier" BETWEEN 1 AND 2),
  CONSTRAINT "VipSubscription_expiration_check" CHECK ("expiresAt" > "startsAt")
);

CREATE TABLE "NobilitySubscription" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "tier" TEXT NOT NULL,
  "startsAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "expiresAt" TIMESTAMP(3) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "NobilitySubscription_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "NobilitySubscription_tier_check"
    CHECK ("tier" IN ('BRONZE', 'SILVER', 'GOLD', 'DIAMOND', 'LEGENDARY', 'ROYAL')),
  CONSTRAINT "NobilitySubscription_expiration_check" CHECK ("expiresAt" > "startsAt")
);

CREATE TABLE "FriendRequest" (
  "id" TEXT NOT NULL,
  "senderId" TEXT NOT NULL,
  "receiverId" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'PENDING',
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "FriendRequest_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "FriendRequest_distinct_users_check" CHECK ("senderId" <> "receiverId"),
  CONSTRAINT "FriendRequest_status_check" CHECK ("status" IN ('PENDING', 'ACCEPTED', 'DECLINED'))
);

CREATE TABLE "Friendship" (
  "userAId" TEXT NOT NULL,
  "userBId" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "Friendship_pkey" PRIMARY KEY ("userAId", "userBId"),
  CONSTRAINT "Friendship_ordered_users_check" CHECK ("userAId" < "userBId")
);

CREATE TABLE "UserBlock" (
  "id" TEXT NOT NULL,
  "ownerId" TEXT NOT NULL,
  "targetUserId" TEXT,
  "roomId" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "UserBlock_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "UserBlock_one_target_check"
    CHECK (("targetUserId" IS NOT NULL) <> ("roomId" IS NOT NULL))
);

CREATE TABLE "DirectConversation" (
  "id" TEXT NOT NULL,
  "userAId" TEXT NOT NULL,
  "userBId" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "DirectConversation_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "DirectConversation_ordered_users_check" CHECK ("userAId" < "userBId")
);

CREATE TABLE "DirectMessage" (
  "id" TEXT NOT NULL,
  "conversationId" TEXT NOT NULL,
  "senderId" TEXT NOT NULL,
  "body" VARCHAR(4000) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "DirectMessage_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "AppNotification" (
  "id" TEXT NOT NULL,
  "recipientId" TEXT NOT NULL,
  "actorId" TEXT,
  "type" TEXT NOT NULL,
  "title" VARCHAR(160) NOT NULL,
  "body" VARCHAR(500) NOT NULL,
  "metadata" JSONB NOT NULL DEFAULT '{}',
  "readAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "AppNotification_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "UserPresence" (
  "userId" TEXT NOT NULL,
  "isOnline" BOOLEAN NOT NULL DEFAULT false,
  "lastSeenAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "UserPresence_pkey" PRIMARY KEY ("userId")
);

CREATE UNIQUE INDEX "FriendRequest_senderId_receiverId_key"
  ON "FriendRequest"("senderId", "receiverId");
CREATE INDEX "FriendRequest_receiverId_status_createdAt_idx"
  ON "FriendRequest"("receiverId", "status", "createdAt");
CREATE INDEX "FriendRequest_senderId_status_createdAt_idx"
  ON "FriendRequest"("senderId", "status", "createdAt");
CREATE INDEX "Friendship_userBId_createdAt_idx"
  ON "Friendship"("userBId", "createdAt");
CREATE UNIQUE INDEX "UserBlock_ownerId_targetUserId_key"
  ON "UserBlock"("ownerId", "targetUserId");
CREATE UNIQUE INDEX "UserBlock_ownerId_roomId_key"
  ON "UserBlock"("ownerId", "roomId");
CREATE INDEX "UserBlock_targetUserId_idx" ON "UserBlock"("targetUserId");
CREATE INDEX "UserBlock_roomId_idx" ON "UserBlock"("roomId");
CREATE UNIQUE INDEX "DirectConversation_userAId_userBId_key"
  ON "DirectConversation"("userAId", "userBId");
CREATE INDEX "DirectConversation_userAId_updatedAt_idx"
  ON "DirectConversation"("userAId", "updatedAt");
CREATE INDEX "DirectConversation_userBId_updatedAt_idx"
  ON "DirectConversation"("userBId", "updatedAt");
CREATE INDEX "DirectMessage_conversationId_createdAt_idx"
  ON "DirectMessage"("conversationId", "createdAt");
CREATE INDEX "DirectMessage_senderId_createdAt_idx"
  ON "DirectMessage"("senderId", "createdAt");
CREATE INDEX "AppNotification_recipientId_readAt_createdAt_idx"
  ON "AppNotification"("recipientId", "readAt", "createdAt");
CREATE INDEX "VipSubscription_userId_expiresAt_idx"
  ON "VipSubscription"("userId", "expiresAt");
CREATE INDEX "NobilitySubscription_userId_expiresAt_idx"
  ON "NobilitySubscription"("userId", "expiresAt");
CREATE INDEX "GiftTransaction_roomId_createdAt_idx"
  ON "GiftTransaction"("roomId", "createdAt");

ALTER TABLE "VipSubscription"
  ADD CONSTRAINT "VipSubscription_userId_fkey"
  FOREIGN KEY ("userId") REFERENCES "User"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "NobilitySubscription"
  ADD CONSTRAINT "NobilitySubscription_userId_fkey"
  FOREIGN KEY ("userId") REFERENCES "User"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "FriendRequest"
  ADD CONSTRAINT "FriendRequest_senderId_fkey"
  FOREIGN KEY ("senderId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "FriendRequest"
  ADD CONSTRAINT "FriendRequest_receiverId_fkey"
  FOREIGN KEY ("receiverId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "Friendship"
  ADD CONSTRAINT "Friendship_userAId_fkey"
  FOREIGN KEY ("userAId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "Friendship"
  ADD CONSTRAINT "Friendship_userBId_fkey"
  FOREIGN KEY ("userBId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "UserBlock"
  ADD CONSTRAINT "UserBlock_ownerId_fkey"
  FOREIGN KEY ("ownerId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "UserBlock"
  ADD CONSTRAINT "UserBlock_targetUserId_fkey"
  FOREIGN KEY ("targetUserId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "UserBlock"
  ADD CONSTRAINT "UserBlock_roomId_fkey"
  FOREIGN KEY ("roomId") REFERENCES "Room"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DirectConversation"
  ADD CONSTRAINT "DirectConversation_userAId_fkey"
  FOREIGN KEY ("userAId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DirectConversation"
  ADD CONSTRAINT "DirectConversation_userBId_fkey"
  FOREIGN KEY ("userBId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DirectMessage"
  ADD CONSTRAINT "DirectMessage_conversationId_fkey"
  FOREIGN KEY ("conversationId") REFERENCES "DirectConversation"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DirectMessage"
  ADD CONSTRAINT "DirectMessage_senderId_fkey"
  FOREIGN KEY ("senderId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "AppNotification"
  ADD CONSTRAINT "AppNotification_recipientId_fkey"
  FOREIGN KEY ("recipientId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "AppNotification"
  ADD CONSTRAINT "AppNotification_actorId_fkey"
  FOREIGN KEY ("actorId") REFERENCES "PublicProfile"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "UserPresence"
  ADD CONSTRAINT "UserPresence_userId_fkey"
  FOREIGN KEY ("userId") REFERENCES "PublicProfile"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "GiftTransaction"
  ADD CONSTRAINT "GiftTransaction_roomId_fkey"
  FOREIGN KEY ("roomId") REFERENCES "Room"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE "VipSubscription" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "VipSubscription" FORCE ROW LEVEL SECURITY;
CREATE POLICY "VipSubscription_owner_access" ON "VipSubscription"
  FOR SELECT USING ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));
CREATE POLICY "VipSubscription_owner_insert" ON "VipSubscription"
  FOR INSERT WITH CHECK ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "NobilitySubscription" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "NobilitySubscription" FORCE ROW LEVEL SECURITY;
CREATE POLICY "NobilitySubscription_owner_access" ON "NobilitySubscription"
  FOR SELECT USING ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));
CREATE POLICY "NobilitySubscription_owner_insert" ON "NobilitySubscription"
  FOR INSERT WITH CHECK ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "FriendRequest" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "FriendRequest" FORCE ROW LEVEL SECURITY;
CREATE POLICY "FriendRequest_participant_select" ON "FriendRequest"
  FOR SELECT USING (
    "senderId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "receiverId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "FriendRequest_sender_insert" ON "FriendRequest"
  FOR INSERT WITH CHECK (
    "senderId" = NULLIF(current_setting('app.current_user_id', true), '')
    AND "status" = 'PENDING'
  );
CREATE POLICY "FriendRequest_receiver_update" ON "FriendRequest"
  FOR UPDATE
  USING ("receiverId" = NULLIF(current_setting('app.current_user_id', true), ''))
  WITH CHECK ("receiverId" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "Friendship" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "Friendship" FORCE ROW LEVEL SECURITY;
CREATE POLICY "Friendship_participant_select" ON "Friendship"
  FOR SELECT USING (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "Friendship_participant_insert" ON "Friendship"
  FOR INSERT WITH CHECK (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "Friendship_participant_delete" ON "Friendship"
  FOR DELETE USING (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  );

ALTER TABLE "UserBlock" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "UserBlock" FORCE ROW LEVEL SECURITY;
CREATE POLICY "UserBlock_owner_or_target_select" ON "UserBlock"
  FOR SELECT USING (
    "ownerId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "targetUserId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "UserBlock_owner_insert" ON "UserBlock"
  FOR INSERT WITH CHECK ("ownerId" = NULLIF(current_setting('app.current_user_id', true), ''));
CREATE POLICY "UserBlock_owner_delete" ON "UserBlock"
  FOR DELETE USING ("ownerId" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "DirectConversation" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "DirectConversation" FORCE ROW LEVEL SECURITY;
CREATE POLICY "DirectConversation_participant_access" ON "DirectConversation"
  FOR SELECT USING (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "DirectConversation_participant_insert" ON "DirectConversation"
  FOR INSERT WITH CHECK (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "DirectConversation_participant_update" ON "DirectConversation"
  FOR UPDATE
  USING (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  )
  WITH CHECK (
    "userAId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "userBId" = NULLIF(current_setting('app.current_user_id', true), '')
  );

ALTER TABLE "DirectMessage" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "DirectMessage" FORCE ROW LEVEL SECURITY;
CREATE POLICY "DirectMessage_participant_select" ON "DirectMessage"
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM "DirectConversation" AS conversation
      WHERE conversation."id" = "DirectMessage"."conversationId"
        AND (
          conversation."userAId" = NULLIF(current_setting('app.current_user_id', true), '')
          OR conversation."userBId" = NULLIF(current_setting('app.current_user_id', true), '')
        )
    )
  );
CREATE POLICY "DirectMessage_sender_insert" ON "DirectMessage"
  FOR INSERT WITH CHECK (
    "senderId" = NULLIF(current_setting('app.current_user_id', true), '')
    AND EXISTS (
      SELECT 1 FROM "DirectConversation" AS conversation
      WHERE conversation."id" = "DirectMessage"."conversationId"
        AND (
          conversation."userAId" = NULLIF(current_setting('app.current_user_id', true), '')
          OR conversation."userBId" = NULLIF(current_setting('app.current_user_id', true), '')
        )
    )
  );

ALTER TABLE "AppNotification" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "AppNotification" FORCE ROW LEVEL SECURITY;
CREATE POLICY "AppNotification_recipient_select" ON "AppNotification"
  FOR SELECT USING ("recipientId" = NULLIF(current_setting('app.current_user_id', true), ''));
CREATE POLICY "AppNotification_actor_insert" ON "AppNotification"
  FOR INSERT WITH CHECK (
    "actorId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR (
      "actorId" IS NULL
      AND "recipientId" = NULLIF(current_setting('app.current_user_id', true), '')
    )
  );
CREATE POLICY "AppNotification_recipient_update" ON "AppNotification"
  FOR UPDATE
  USING ("recipientId" = NULLIF(current_setting('app.current_user_id', true), ''))
  WITH CHECK ("recipientId" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "UserPresence" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "UserPresence" FORCE ROW LEVEL SECURITY;
CREATE POLICY "UserPresence_authenticated_select" ON "UserPresence"
  FOR SELECT USING (NULLIF(current_setting('app.current_user_id', true), '') IS NOT NULL);
CREATE POLICY "UserPresence_owner_insert" ON "UserPresence"
  FOR INSERT WITH CHECK ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));
CREATE POLICY "UserPresence_owner_update" ON "UserPresence"
  FOR UPDATE
  USING ("userId" = NULLIF(current_setting('app.current_user_id', true), ''))
  WITH CHECK ("userId" = NULLIF(current_setting('app.current_user_id', true), ''));

ALTER TABLE "GiftTransaction" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "GiftTransaction" FORCE ROW LEVEL SECURITY;
CREATE POLICY "GiftTransaction_participant_select" ON "GiftTransaction"
  FOR SELECT USING (
    "senderId" = NULLIF(current_setting('app.current_user_id', true), '')
    OR "receiverId" = NULLIF(current_setting('app.current_user_id', true), '')
  );
CREATE POLICY "GiftTransaction_sender_insert" ON "GiftTransaction"
  FOR INSERT WITH CHECK ("senderId" = NULLIF(current_setting('app.current_user_id', true), ''));

GRANT SELECT, INSERT ON TABLE "VipSubscription", "NobilitySubscription" TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "FriendRequest" TO amir_runtime;
GRANT SELECT, INSERT, DELETE ON TABLE "Friendship", "UserBlock" TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "DirectConversation" TO amir_runtime;
GRANT SELECT, INSERT ON TABLE "DirectMessage" TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "AppNotification" TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "UserPresence" TO amir_runtime;
GRANT SELECT, INSERT ON TABLE "GiftTransaction" TO amir_runtime;
