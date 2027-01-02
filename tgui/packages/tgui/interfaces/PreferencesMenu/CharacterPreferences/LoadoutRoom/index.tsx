// THIS IS AN APHELION UI FILE
import { useAtomValue } from 'jotai';
import { Suspense, useDeferredValue, useEffect } from 'react';
import { useBackend } from 'tgui/backend';
import { readyIconMapUrlAtom } from 'tgui/iconMap';

import type { CatalogueRef } from '../../../common/catalogue';
import { DiagnosticLoader } from '../../../common/DiagnosticLoader';
import { Browser } from './Browser';
import {
  isShownCatalogue,
  type LoadoutData,
  useCatalogueFile,
  useShownCatalogue,
} from './catalogue';
import { Portrait } from './Portrait';
import { Presets } from './Presets';
import { LOADOUT } from './tryOn';

/** The Loadout tab: what the character brings along, and everything there is to choose from. */
export function LoadoutPage() {
  const { act, data } = useBackend<LoadoutData>();
  const catalogue = data.loadout_catalogue;

  useEffect(() => {
    if (!catalogue) {
      act('loadout_catalogue');
    }
    act('open_style_list', { preference: LOADOUT });
    return () => act('open_style_list');
  }, []);

  return (
    <div
      className="LoadoutRoom AugmentsRoom AugmentsRoom--augments AugStage"
      data-window-fit="fixed"
    >
      <div className="LoadoutRoom__character">
        <Portrait />
        <Presets />
      </div>
      {catalogue ? <Loaded catalogue={catalogue} /> : <Loading />}
    </div>
  );
}

function Loaded(props: { catalogue: CatalogueRef }) {
  const catalogue = useShownCatalogue(props.catalogue);
  // Start the request now, but read a cold file in the background. This
  // keeps the loader visible without delaying the tiles behind a new
  // Suspense fallback. A catalogue we already showed opens immediately.
  const read = useDeferredValue(true, isShownCatalogue(catalogue));
  return (
    <Suspense fallback={<Loading />}>
      {read ? <Contents catalogue={catalogue} /> : <Loading />}
    </Suspense>
  );
}

function Contents({ catalogue }: { catalogue: CatalogueRef }) {
  const file = useCatalogueFile(catalogue);
  // React skips items that did not change. If the icon map arrives after the items, the new key makes React draw the items again.
  const iconMap = useAtomValue(readyIconMapUrlAtom);
  return file ? <Browser key={iconMap} file={file} /> : <Loading />;
}

function Loading() {
  return (
    <>
      <div className="LoadoutRoom__tabs" />
      <div className="LoadoutRoom__loading">
        <DiagnosticLoader label="Loading the items" />
      </div>
    </>
  );
}
