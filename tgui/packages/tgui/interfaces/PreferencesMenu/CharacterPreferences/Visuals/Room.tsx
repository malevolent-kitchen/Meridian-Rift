// THIS IS AN APHELION UI FILE
import { useAtom, useAtomValue } from 'jotai';
import { memo, useEffect, useState } from 'react';
import { classes } from 'tgui-core/react';

import { LIGHTS_OFF_SHADE } from '../../../common/LightsOff';
import { ANATOMY_BOX } from '../CharacterPreview/anatomyFit';
import { previewLightsOffAtom } from '../CharacterPreview/lights';
import { spacedAtom } from './spaced';

// In ms. Has to match $spacing in _visuals-room.scss.
const SPACING = 2200;

export const Room = memo(function Room() {
  const dark = useAtomValue(previewLightsOffAtom);
  const [spaced, setSpaced] = useAtom(spacedAtom);

  useEffect(() => {
    if (!spaced) {
      return;
    }
    const end = () => setSpaced(null);
    const timer = setTimeout(end, SPACING);
    window.addEventListener('pointerdown', end);
    window.addEventListener('keydown', end);
    return () => {
      clearTimeout(timer);
      window.removeEventListener('pointerdown', end);
      window.removeEventListener('keydown', end);
    };
  }, [spaced, setSpaced]);

  return (
    <>
      <div className="chamber">
        <div
          className={classes([
            'Visuals__room',
            dark && 'is-unlit',
            spaced && 'is-open',
          ])}
          aria-hidden="true"
        >
          <div className="airlock">
            {spaced && (
              <>
                <i className="space" />
                <i className="sill" />
              </>
            )}
            <i className="door" />
            <i className="door is-right" />
            <i className="floor" />
            <i className="walls" />
            <i className="light" />
          </div>
          <Lamp />
          <Lamp worn />
          {dark && <i style={{ background: LIGHTS_OFF_SHADE }} />}
        </div>
      </div>
      {spaced && (
        <div className="Visuals__spaced" style={ANATOMY_BOX} aria-hidden="true">
          <img alt="" src={spaced.picture} style={spaced.style} />
        </div>
      )}
    </>
  );
});

function Lamp({ worn }: { worn?: boolean }) {
  const [flickers, setFlickers] = useState(0);
  const flicker = () => setFlickers((count) => count + 1);

  useEffect(() => {
    if (worn) {
      const timer = setTimeout(flicker, 10_000 + Math.random() * 20_000);
      return () => clearTimeout(timer);
    }
  }, [worn, flickers]);

  return (
    <i
      key={flickers}
      className={classes([
        'lamp',
        worn && 'is-right',
        !!flickers && 'is-flickering',
      ])}
      onClick={flicker}
    />
  );
}
