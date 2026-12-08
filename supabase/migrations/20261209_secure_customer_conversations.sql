-- Private customer conversations through the loza-customer-chat Edge Function.
-- Existing message rows remain intact; messages created before this migration keep a NULL token hash.

ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS conversation_token_hash text;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'messages_conversation_token_hash_format'
      AND conrelid = 'public.messages'::regclass
  ) THEN
    ALTER TABLE public.messages
      ADD CONSTRAINT messages_conversation_token_hash_format
      CHECK (
        conversation_token_hash IS NULL
        OR conversation_token_hash ~ '^[a-f0-9]{64}$'
      );
  END IF;
END
$$;

CREATE INDEX IF NOT EXISTS messages_conversation_token_created_at_idx
  ON public.messages (conversation_token_hash, created_at)
  WHERE conversation_token_hash IS NOT NULL;

-- Customers must submit through the Edge Function, which stores only a SHA-256 hash.
-- The service key stays on the server; the browser cannot read the messages table.
DROP POLICY IF EXISTS "customer submit messages" ON public.messages;
REVOKE INSERT ON TABLE public.messages FROM anon, PUBLIC;
