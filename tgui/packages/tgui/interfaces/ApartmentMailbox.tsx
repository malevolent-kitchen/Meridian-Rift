// THIS IS AN APHELION UI FILE
import { Button, NoticeBox, Section, Table } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Data = {
  items: { name: string; ref: string }[];
};

export const ApartmentMailbox = (props) => {
  const { act, data } = useBackend<Data>();
  const { items = [] } = data;

  return (
    <Window width={325} height={400}>
      <Window.Content scrollable>
        {items.length === 0 && <NoticeBox>Nothing here right now.</NoticeBox>}
        {items.length > 0 && (
          <Section title="Lost & Found">
            <Table>
              {items.map((item) => (
                <Table.Row key={item.ref}>
                  <Table.Cell>{item.name}</Table.Cell>
                  <Table.Cell textAlign="right">
                    <Button
                      content="Retrieve"
                      onClick={() =>
                        act('retrieve', {
                          ref: item.ref,
                        })
                      }
                    />
                  </Table.Cell>
                </Table.Row>
              ))}
            </Table>
          </Section>
        )}
      </Window.Content>
    </Window>
  );
};
