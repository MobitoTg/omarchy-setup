-- Laptop touchpad: two-finger tap or click for right click.
-- These match today's Hyprland/Omarchy defaults; they are pinned here so the
-- laptop keeps this behaviour if the defaults ever change.
hl.config({
  input = {
    touchpad = {
      natural_scroll = false,
      tap_to_click = true,
      clickfinger_behavior = true,
    },
  },
})
