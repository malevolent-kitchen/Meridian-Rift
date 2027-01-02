## Smaller updates

Module ID: TGUI_UPDATES

### Description:

If a window calls `ui.skip_known_data()` before it opens, its updates only carry the data that changed. The server
remembers what it sent, as JSON for each key, and leaves out every value that is still the same. The page keeps the
values it has. The interface does not need any changes, and `ui_data()` still returns everything.

Only use this for a window that sends a lot of data and changes little of it, because the comparison costs the server
about as much as it saves. So far only character setup uses it. Its long texts and painted markings no longer go with
every click.

- `in_parts` names the keys that hold a list of parts, such as the groups of a character's settings. The server compares
  and sends each part on its own, under `data_parts`. If a part is gone, the server sends it as null and the page drops
  it.
- A window that opens, reloads or asks for a full update gets everything.
- Custom data (`ui.send_update(custom_data)`) is always sent. The next update sends those keys again.

### TG Proc/File Changes:

- `code/modules/tgui/tgui.dm`: `/datum/tgui/proc/get_payload()`
- `code/modules/client/preferences.dm`: `/datum/preferences/ui_interact()` calls `skip_known_data()`
- `tgui/packages/tgui/events/handlers/update.ts`: puts the parts in place

### Modular Overrides:

- N/A

### Defines:

- N/A

### Included files that are not contained in this module:

- `code/modules/unit_tests/~nova/tgui_updates.dm`
- `tgui/packages/tgui/events/handlers/update.test.ts`
