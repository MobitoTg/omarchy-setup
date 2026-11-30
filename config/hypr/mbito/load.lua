-- Loads ~/.config/hypr/mbito/host/<name>.lua when the chosen profile has one.
-- Usage: require("hypr.mbito.load")("bindings")
-- Not wrapped in pcall on purpose: a syntax error in a host file must still
-- show up in `hyprctl configerrors`.
return function(name)
  local path = os.getenv("HOME") .. "/.config/hypr/mbito/host/" .. name .. ".lua"
  local f = io.open(path, "r")
  if f then
    f:close()
    require("hypr.mbito.host." .. name)
  end
end
