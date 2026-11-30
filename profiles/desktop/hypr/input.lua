-- Desktop-only input settings.
--
-- compose:ralt makes Right Alt a compose key (for accented letters). It may
-- stop Omarchy's Right-Alt push-to-talk dictation from seeing the key; delete
-- this block if you want push-to-talk on Right Alt.
hl.config({
  input = {
    kb_options = "compose:ralt",
  },
})
