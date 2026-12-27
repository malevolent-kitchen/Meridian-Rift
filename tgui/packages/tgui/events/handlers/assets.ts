import { loadMappings } from 'common/assets';
// import { fetchRetry } from 'tgui-core/http'; // @mod REMOVE - ICON_MAP - tg #98320
import { loadedMappings } from '../../assets';
import { loadIconMap } from '../../iconMap'; // @mod ADD - ICON_MAP - tg #98320

/// --------- Handlers ------------------------------------------------------///

export function handleLoadAssets(payload: Record<string, string>): void {
  loadMappings(payload, loadedMappings);

  /* // @mod REMOVE START - ICON_MAP - tg #98320
  if (
    'icon_ref_map.json' in payload &&
    Byond.iconRefMap &&
    Object.keys(Byond.iconRefMap).length === 0
  ) {
    fetchRetry(payload['icon_ref_map.json'])
      .then((res) => res.json())
      .then(setIconRefMap)
      .catch(console.error);
  }
  */ // @mod REMOVE END
  // @mod ADD START - ICON_MAP - tg #98320
  if (payload['icon_ref_map.json']) {
    void loadIconMap(payload['icon_ref_map.json']);
  }
  // @mod ADD END
}

/* // @mod REMOVE START - ICON_MAP - tg #98320
/// --------- Helpers -------------------------------------------------------///

// https://biomejs.dev/linter/rules/no-assign-in-expressions/
function setIconRefMap(map: Record<string, string>): void {
  Byond.iconRefMap = map;
}
*/ // @mod REMOVE END
