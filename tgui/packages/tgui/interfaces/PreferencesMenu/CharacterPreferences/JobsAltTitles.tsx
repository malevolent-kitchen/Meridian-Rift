// THIS IS A NOVA SECTOR UI FILE

import { memo } from 'react';
import { useBackend } from 'tgui/backend';
import {
  Box,
  Button,
  Floating,
  Icon,
} from 'tgui-core/components';

import type {
  Job,
  PreferencesMenuData,
} from '../types';

import { useServerPrefs } from '../useServerPrefs';

type JobTitleProps = {
  job: Job;
  name: string;
};

export function JobTitle(props: JobTitleProps) {
  const { job, name } = props;
  const { data } = useBackend<PreferencesMenuData>();
  // The tooltip around this adds new handlers to the props each time, which would draw the menu again.
  return (
    <TitleMenu job={job} name={name} selected={data.job_alt_titles?.[name]} />
  );
}

const TitleMenu = memo(function TitleMenu(
  props: JobTitleProps & { selected?: string },
) {
  const { job, name, selected } = props;
  const { act } = useBackend<PreferencesMenuData>();
  const serverData = useServerPrefs();
  const altTitleSelected = selected ?? name;
  const departmentColor =
    serverData?.jobs.departments[job.department]?.color ?? 'grey';

  if (!job.alt_titles?.length) {
    return <>{name}</>;
  }

  return (
    <Floating
      placement="bottom-start"
      stopChildPropagation
      content={
        <Box
          className="PreferencesMenu__Jobs__altTitleMenu"
          style={
            {
              '--department-color': departmentColor,
            } as React.CSSProperties
          }
        >
        {job.alt_titles.map((title) => (
          <Button
            key={title}
            fluid
            color="transparent"
            selected={title === altTitleSelected}
            onClick={() => act('set_job_title', { job: name, new_title: title })}
          >
            {title}
          </Button>
        ))}
      </Box>
    }
    >
      <Box as="span" style={{ cursor: 'pointer', display: 'flex', alignItems: 'center' }}>
        <Box style={{ flex: 1, minWidth: 0 }}>
          {altTitleSelected}
        </Box>
      <Icon name="caret-down" ml={0.5} style={{ opacity: 0.45 }} />
    </Box>
    </Floating>
  );
});
