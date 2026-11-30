# Plugin patches

Small local changes to third-party bar plugins. `bootstrap.sh` applies each
`<plugin-id>.patch` with `git apply` inside `~/.config/omarchy/plugins/<plugin-id>`,
skips it if already applied, and warns if it no longer applies.

| Patch | What it does |
|---|---|
| `kyeotic.sysmon.patch` | Adds a `"gpu"` setting to the SysMon bar widget: `"auto"` (default) hides the GPU reading when no GPU usage can be read (for example, integrated Intel graphics); `"show"` and `"hide"` force it. Made against the pinned commit in `../plugins.txt`. |

`omarchy plugin update` resets the plugin to upstream; re-run `bootstrap.sh` afterwards.
