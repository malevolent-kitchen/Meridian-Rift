# Engineering power monitoring and SMES allocation

Module ID `POWER_MONITOR`

The engineering console and AmpCheck share one meter per reachable powernet. Each meter keeps its own supply and draw history. SMES inputs share spare energy after active loads, and banks on the same output grid share the load that remains after generation.

## Data lifetime

Both hosts follow the SMES connections in either direction. The console's grid comes first in the packet. The map labels the reachable grid with the most APCs as Main and breaks ties by meter ID.

- Each station minimap stores one floor plan. The meter caches cable routes until the wiring changes. Short runs use coordinate triples and larger grids use compressed PNG masks. Catwalks and solar floors can carry visible cables even where the floor plan is blank.
- `ui_static_data()` sends the layout, device positions and up to 60 graph samples per grid. A wiring refresh reuses the window's floor plans.
- `ui_data()` sends the layout version, live readings and the latest graph sample. Viewers share a grid's readings within a world tick. Each graph advances every five seconds.
- A meter expires after five minutes without a connected console. Only metered grids track individual generators. The Supermatter Engine row combines its chamber's Tesla coils on that grid. Each contiguous RB-MK2 array has one row.

## Upstream integration

Search for `APHELION EDIT` and `POWER_MONITOR` to locate the changes. The project file lists the module's paths above the generated includes so Dream Maker preserves the edit markers.

| File | Why it changes |
| --- | --- |
| `code/controllers/subsystem/machines.dm` | All SMES requests must compete for the same tick's surplus. |
| `code/modules/power/apc/apc_main.dm` | APC charging must leave room for depleted branches. Changing an APC's area also invalidates the displayed layout. |
| `code/modules/power/apc/apc_power_proc.dm` | An APC terminal can change owners without a cable change. |
| `code/modules/power/cable.dm` | Cutting a link changes the directions drawn at both ends. |
| `code/modules/power/power.dm` | Metered grids need each generator's contribution separately from storage. |
| `code/modules/power/powernet.dm` | Connections invalidate cached maps and readings. Output refunds must settle before the meter records the tick. |
| `code/modules/power/smes.dm` | The shared allocation pass needs the input terminal and output offer for each bank. Charge indicators must reflect settled output. |
| `code/modules/power/monitor.dm` | The standalone console uses the shared meter. |
| `code/modules/modular_computers/file_system/programs/powermonitor.dm` | The NTOS program uses the same readings and layout. |
| `tgui/packages/tgui/interfaces/PowerMonitor.tsx` | Both hosts share the grid view. The CE console still imports its APC display helpers here. |
| `tgui/packages/tgui/interfaces/NtosPowerMonitor.tsx` | The NTOS window needs room for the same map and readings. |
| `tgui/packages/tgui/styles/main.scss` | The shared stylesheet loads the monitor's scoped styles. |
| `tgstation.dme` | Registers the four DM files in this module. |

## Related files

The UI components live in `tgui/packages/tgui/interfaces/PowerMonitor/`. Both hosts use the `power_monitor` spritesheet for cable junctions, SMES units and APCs. Generator icons come from the source pins. The bundled Noto Sans font is distributed under the [SIL Open Font License](../../../tgui/packages/tgui/styles/interfaces/PowerMonitor/OFL.txt).

The console builds on the original SS13 power monitor. Wolfgate's power console inspired the map and connection views.
