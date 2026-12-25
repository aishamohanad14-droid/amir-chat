REVOKE ALL ON TABLE
  "VipSubscription",
  "NobilitySubscription",
  "FriendRequest",
  "Friendship",
  "UserBlock",
  "DirectConversation",
  "DirectMessage",
  "AppNotification",
  "UserPresence",
  "GiftTransaction"
FROM amir_runtime;

GRANT SELECT, INSERT ON TABLE "VipSubscription", "NobilitySubscription"
TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "FriendRequest" TO amir_runtime;
GRANT SELECT, INSERT, DELETE ON TABLE "Friendship", "UserBlock"
TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "DirectConversation"
TO amir_runtime;
GRANT SELECT, INSERT ON TABLE "DirectMessage", "GiftTransaction"
TO amir_runtime;
GRANT SELECT, INSERT, UPDATE ON TABLE "AppNotification", "UserPresence"
TO amir_runtime;
