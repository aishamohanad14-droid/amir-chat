DROP INDEX IF EXISTS "CoinTransaction_kind_reference_key";

CREATE TABLE "PurchaseReceipt" (
    "tokenHash" TEXT NOT NULL,
    "productId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "PurchaseReceipt_pkey" PRIMARY KEY ("tokenHash")
);
