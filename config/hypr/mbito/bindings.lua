-- mbito's personal bindings, shared by every profile.
-- bootstrap.sh links this to ~/.config/hypr/mbito/bindings.lua and loads it
-- from a short stub in ~/.config/hypr/bindings.lua. Profile-only bindings live
-- in profiles/<profile>/hypr/bindings.lua and load at the bottom of this file.
--
-- See current bindings and descriptions: omarchy menu keybindings --print

-- VS Code. Replaces the default editor binding.
hl.unbind("SUPER + SHIFT + N")
o.bind("SUPER + SHIFT + N", "Editor", "code")

-- Discord. Free key.
o.bind("SUPER + D", "Discord", "omarchy-launch-webapp https://discord.com/channels/@me")

-- Claude. Replaces the default HEY Calendar binding.
hl.unbind("SUPER + SHIFT + C")
o.bind("SUPER + SHIFT + C", "Claude", "omarchy-launch-webapp https://claude.ai")

-- My portfolio. Free key.
o.bind("SUPER + M", "Mobito", "omarchy-launch-webapp https://mbitopm.com")

-- GitHub. Replaces the default Signal binding.
hl.unbind("SUPER + SHIFT + G")
o.bind("SUPER + SHIFT + G", "GitHub", "omarchy-launch-webapp https://github.com")

-- eBay. Replaces the default HEY binding.
hl.unbind("SUPER + SHIFT + E")
o.bind("SUPER + SHIFT + E", "eBay", "omarchy-launch-webapp https://www.ebay.com")

-- Amazon. Replaces the default ChatGPT binding.
hl.unbind("SUPER + SHIFT + A")
o.bind("SUPER + SHIFT + A", "Amazon", "omarchy-launch-webapp https://www.amazon.com")

-- ChatGPT, moved off SUPER + SHIFT + A to make room for Amazon.
o.bind("SUPER + SHIFT + Z", "ChatGPT", "omarchy-launch-webapp https://chatgpt.com")

-- Xbox Cloud Gaming. Replaces the default X binding.
hl.unbind("SUPER + SHIFT + X")
o.bind("SUPER + SHIFT + X", "Xbox", "omarchy-launch-webapp https://www.xbox.com/en-US/play")

-- Apple Music. Replaces the default Music (Spotify) binding.
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + SHIFT + M", "Apple Music", "omarchy-launch-webapp https://music.apple.com")

-- X, moved off SUPER + SHIFT + X since that now opens Xbox.
o.bind("SUPER + SHIFT + T", "X", "omarchy-launch-webapp https://x.com/")

require("hypr.mbito.load")("bindings")
