// THIS IS AN APHELION UI FILE
import { useState } from 'react';
import { Button, Stack } from 'tgui-core/components';

import { PersonalityTable } from './PersonalityTable';
import { QuirkColumns } from './QuirkColumns';

export function QuirkPersonalityPage() {
  const [personality, setPersonality] = useState(false);

  return (
    <Stack fill vertical>
      <Stack.Item>
        <Stack>
          <Stack.Item grow>
            <Button
              fluid
              align="center"
              fontSize="14px"
              selected={!personality}
              onClick={() => setPersonality(false)}
            >
              Quirks
            </Button>
          </Stack.Item>
          <Stack.Item grow>
            <Button
              fluid
              align="center"
              fontSize="14px"
              selected={personality}
              onClick={() => setPersonality(true)}
            >
              Personality
            </Button>
          </Stack.Item>
        </Stack>
      </Stack.Item>
      <Stack.Item grow minHeight={0}>
        {/* The Augments+ room's class carries each theme's --aug-* colours. */}
        <div
          className="QuirksPersonality AugmentsRoom--augments"
          data-window-fit="fixed"
        >
          {personality ? <PersonalityTable /> : <QuirkColumns />}
        </div>
      </Stack.Item>
    </Stack>
  );
}
