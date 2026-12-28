/**
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */
import { useState } from 'react';
import { JSONTree } from 'react-json-tree';
import { Divider, Section, Stack, Tabs } from 'tgui-core/components'; // @mod WAS - MERIDIAN_UI: import { Divider, NoticeBox, Section, Stack, Tabs } from 'tgui-core/components';
import { useBackend } from '../backend';
import { tgui16 } from '../constants/theme';
import { Pane, Window } from '../layouts';
// @mod ADDITION START - MERIDIAN_UI
import { DiagnosticLoaderPreview } from '../styles/meridianos/debug/DiagnosticLoaderPreview';
import {
  MeridianComponentsPage,
  MeridianShowcase,
  MeridianShowcaseModal,
} from '../styles/meridianos/debug/MeridianShowcase';

// @mod ADDITION END

type Props = {
  panel?: boolean;
};

enum Tab {
  Config = 'config',
  Data = 'data',
  Shared = 'shared',
  Chunks = 'outgoingPayloadQueues',
  Components = 'components',
  LoaderPreview = 'loader-preview', // @mod ADDITION - MERIDIAN_UI
}

const tabs = [
  { name: 'Config', value: Tab.Config },
  { name: 'Data', value: Tab.Data },
  { name: 'Shared', value: Tab.Shared },
  { name: 'Chunks', value: Tab.Chunks },
] as const;

export function KitchenSink(props: Props) {
  const { panel } = props;

  const [activeTab, setActiveTab] = useState(Tab.Config);
  const [showModal, setShowModal] = useState(false); // @mod ADDITION - MERIDIAN_UI

  const Layout = panel ? Pane : Window;

  return (
    // @mod WAS - MERIDIAN_UI: <Layout title="Kitchen Sink" width={600} height={500}>
    <Layout title="MeridianOS Development Showcase" width={800} height={720}>
      <Layout.Content>
        {/* @mod ADDITION START - MERIDIAN_UI */}
        <MeridianShowcase>
          {/* @mod ADDITION END */}
          <Stack fill>
            <Stack.Item grow>
              <Tabs vertical>
                {tabs.map((tab) => (
                  <Tabs.Tab
                    key={tab.name}
                    className="candystripe"
                    selected={activeTab === tab.value}
                    onClick={() => setActiveTab(tab.value)}
                  >
                    {tab.name}
                  </Tabs.Tab>
                ))}
                <Divider />
                <Tabs.Tab
                  selected={activeTab === Tab.Components}
                  onClick={() => setActiveTab(Tab.Components)}
                >
                  Components
                </Tabs.Tab>
                {/* @mod ADDITION START - MERIDIAN_UI */}
                <Tabs.Tab
                  selected={activeTab === Tab.LoaderPreview}
                  onClick={() => setActiveTab(Tab.LoaderPreview)}
                >
                  Loader
                </Tabs.Tab>
                {/* @mod ADDITION END */}
              </Tabs>
            </Stack.Item>
            <Stack.Item grow={4}>
              {activeTab === Tab.Components ? (
                /* // @mod REMOVAL START - MERIDIAN_UI
              <ComponentsPage />
                */ // @mod REMOVAL END
                // @mod ADDITION START - MERIDIAN_UI
                <MeridianComponentsPage
                  onShowModal={() => setShowModal(true)}
                />
              ) : activeTab === Tab.LoaderPreview ? (
                <DiagnosticLoaderPreview />
                // @mod ADDITION END
              ) : (
                <TreePage tab={activeTab} />
              )}
            </Stack.Item>
          </Stack>
          {/* @mod ADDITION START - MERIDIAN_UI */}
        </MeridianShowcase>
        {/* @mod ADDITION END */}
      </Layout.Content>
      {/* @mod ADDITION START - MERIDIAN_UI */}
      {showModal && (
        <MeridianShowcaseModal onClose={() => setShowModal(false)} />
      )}
      {/* @mod ADDITION END */}
    </Layout>
  );
}

/* // @mod REMOVAL START - MERIDIAN_UI
function ComponentsPage() {
  return (
    <Section fill>
      <NoticeBox info>All component stories have been moved.</NoticeBox>
      View them here{' '}
      <a href="https://tgstation.github.io/tgui-core">
        https://tgstation.github.io/tgui-core
      </a>
    </Section>
  );
}
*/ // @mod REMOVAL END

type TreeProps = {
  tab: Tab;
};

function TreePage(props: TreeProps) {
  const { tab } = props;

  const backend = useBackend();
  const inView = backend[tab];

  return (
    <Section
      fill
      scrollable
      title={`${backend.config.interface?.name ?? 'TGUI'} data`} // @mod WAS - MERIDIAN_UI: title={`${backend.config.interface.name ?? 'TGUI'} data`}
    >
      <div style={{ border: 'thin solid var(--color-base)' }}>
        <JSONTree data={inView} theme={tgui16} />
      </div>
    </Section>
  );
}
