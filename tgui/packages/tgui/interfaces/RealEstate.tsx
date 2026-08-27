// THIS IS AN APHELION UI FILE
import { useState } from 'react';
import {
  Box,
  Button,
  Dropdown,
  NoticeBox,
  Section,
  Stack,
  Table,
  Tabs,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { NtosWindow } from '../layouts';

type Data = {
  has_account: boolean;
  balance: number | null;
  my_apartment: MyApartment | null;
  fresh_listings: FreshListing[];
  districts: DistrictSummary[];
  selected_district_id: string | null;
  district_listing: DistrictBuilding[] | null;
  can_return_to_station: boolean;
};

type MyApartment = {
  template_key: string;
  contents_version: number;
  last_saved_at: string | null;
  sell_back_price: number;
};

type FreshListing = {
  template_key: string;
  display_name: string;
  base_price: number;
  width: number;
  height: number;
};

type DistrictSummary = {
  district_id: string;
  display_name: string;
  vacant_count: number;
  total_units: number;
};

// Unit numbers restart at 1 inside each building, so a unit is only addressable as (district, building, unit).
type DistrictBuilding = {
  building_number: number;
  display_name: string;
  units: DistrictUnit[];
};

// A unit's interior is standardized per room_type, not a player choice (see buy_specific_unit() in
// real_estate_program.dm) - template_display_name/width/height/base_price describe whichever template that
// unit's own room_type resolves to (a district can offer more than one room_type, e.g. "normal", "corner" or
// "penthouse"), same fields FreshListing shows for the legacy cross-template picker below.
type DistrictUnit = {
  unit_number: number;
  floor: number;
  vacant: boolean;
  owner_display_name: string | null;
  room_type: string;
  template_display_name: string | null;
  width: number | null;
  height: number | null;
  base_price: number | null;
};

export const RealEstate = (props) => {
  return (
    <NtosWindow width={480} height={550}>
      <NtosWindow.Content>
        <RealEstateContent />
      </NtosWindow.Content>
    </NtosWindow>
  );
};

const RealEstateContent = (props) => {
  const { data } = useBackend<Data>();
  const { has_account } = data;

  if (!has_account) {
    return (
      <NoticeBox>
        You need to insert an ID card into the card slot in order to use this
        application.
      </NoticeBox>
    );
  }

  return (
    <Stack fill vertical>
      <Stack.Item>
        <AccountSection />
      </Stack.Item>
      <Stack.Item>
        <MyApartmentSection />
      </Stack.Item>
      <Stack.Item grow>
        <ListingsSection />
      </Stack.Item>
    </Stack>
  );
};

// District housing and the legacy floating-reservation listings are two independent purchase paths that stay
// live side by side (see the plan's district revision - existing owners and templates are never migrated), so
// they're tabbed here rather than fighting each other for space in one fixed-height window.
const ListingsSection = (props) => {
  const [tab, setTab] = useState<'districts' | 'legacy'>('districts');

  return (
    <Section fill scrollable>
      <Tabs>
        <Tabs.Tab selected={tab === 'districts'} onClick={() => setTab('districts')}>
          District Housing
        </Tabs.Tab>
        <Tabs.Tab selected={tab === 'legacy'} onClick={() => setTab('legacy')}>
          Legacy Listings
        </Tabs.Tab>
      </Tabs>
      {tab === 'districts' ? <DistrictHousingSection /> : <FreshListingsSection />}
    </Section>
  );
};

const AccountSection = (props) => {
  const { data } = useBackend<Data>();
  const { balance } = data;
  return (
    <Section textAlign="center">
      Account balance: {balance} credit{balance === 1 ? '' : 's'}
    </Section>
  );
};

const MyApartmentSection = (props) => {
  const { act, data } = useBackend<Data>();
  const { my_apartment, can_return_to_station } = data;

  if (!my_apartment) {
    return (
      <Section title="My Apartment">
        <Box color="label">You don't own an apartment yet.</Box>
        {!!can_return_to_station && (
          <Box mt={1}>
            <Button icon="right-from-bracket" onClick={() => act('return_to_station')}>
              Return to Station
            </Button>
          </Box>
        )}
      </Section>
    );
  }

  return (
    <Section title="My Apartment">
      <Table>
        <Table.Row>
          <Table.Cell color="label">Template</Table.Cell>
          <Table.Cell>{my_apartment.template_key}</Table.Cell>
        </Table.Row>
        <Table.Row>
          <Table.Cell color="label">Items placed</Table.Cell>
          <Table.Cell>{my_apartment.contents_version > 0 ? 'Furnished' : 'Empty'}</Table.Cell>
        </Table.Row>
        <Table.Row>
          <Table.Cell color="label">Last saved</Table.Cell>
          <Table.Cell>{my_apartment.last_saved_at || 'Never'}</Table.Cell>
        </Table.Row>
      </Table>
      <Box mt={1}>
        <Button icon="house" onClick={() => act('go_home')}>
          Go Home
        </Button>
        <Button
          icon="hand-holding-dollar"
          color="bad"
          onClick={() => act('sell_apartment')}
        >
          Sell Back ({my_apartment.sell_back_price} cr)
        </Button>
        {!!can_return_to_station && (
          <Button
            icon="right-from-bracket"
            onClick={() => act('return_to_station')}
          >
            Return to Station
          </Button>
        )}
      </Box>
    </Section>
  );
};

const FreshListingsSection = (props) => {
  const { act, data } = useBackend<Data>();
  const { fresh_listings = [], my_apartment } = data;

  return (
    <Table mt={1}>
      {fresh_listings.map((listing) => (
        <Table.Row key={listing.template_key} className="candystripe">
          <Table.Cell>{listing.display_name}</Table.Cell>
          <Table.Cell>
            {listing.width}x{listing.height}
          </Table.Cell>
          <Table.Cell>{listing.base_price} cr</Table.Cell>
          <Table.Cell collapsing>
            <Button
              disabled={!!my_apartment}
              onClick={() =>
                act('buy_fresh', { template_key: listing.template_key })
              }
            >
              Buy
            </Button>
          </Table.Cell>
        </Table.Row>
      ))}
    </Table>
  );
};

// Districts are browsed, not just picked from a flat list - occupied units show who already lives there so a
// buyer can choose their own neighbors (the whole point of this section - see the plan's district revision).
// Each unit also shows its own template/size/price (resolved per room_type - see DistrictUnit above), the same
// information FreshListingsSection shows for the legacy cross-template picker below.
const DistrictHousingSection = (props) => {
  const { act, data } = useBackend<Data>();
  const {
    districts = [],
    selected_district_id,
    district_listing = [],
    my_apartment,
  } = data;

  if (!districts.length) {
    return (
      <Box color="label" mt={1}>
        No districts available yet.
      </Box>
    );
  }

  return (
    <>
      <Dropdown
        mt={1}
        width="100%"
        placeholder="Choose a district..."
        options={districts.map((district) => ({
          displayText: `${district.display_name} (${district.vacant_count}/${district.total_units} open)`,
          value: district.district_id,
        }))}
        selected={selected_district_id}
        onSelected={(value) => act('select_district', { district_id: value })}
      />
      {!!selected_district_id &&
        (district_listing || []).map((building) => (
          <Section key={building.building_number} title={building.display_name} mt={1}>
            <Table>
              {building.units.map((unit) => (
                <Table.Row key={unit.unit_number} className="candystripe">
                  <Table.Cell>Unit {unit.unit_number}</Table.Cell>
                  <Table.Cell color="label">Floor {unit.floor}</Table.Cell>
                  <Table.Cell>{unit.template_display_name || '???'}</Table.Cell>
                  <Table.Cell>
                    {unit.width && unit.height
                      ? `${unit.width}x${unit.height}`
                      : '???'}
                  </Table.Cell>
                  <Table.Cell>
                    {unit.base_price !== null ? `${unit.base_price} cr` : '???'}
                  </Table.Cell>
                  <Table.Cell color={unit.vacant ? 'good' : 'label'}>
                    {unit.vacant
                      ? 'Vacant'
                      : `Occupied - ${unit.owner_display_name}`}
                  </Table.Cell>
                  <Table.Cell collapsing>
                    <Button
                      disabled={!unit.vacant || !!my_apartment}
                      onClick={() =>
                        act('buy_specific_unit', {
                          district_id: selected_district_id,
                          building_number: building.building_number,
                          unit_number: unit.unit_number,
                        })
                      }
                    >
                      Buy
                    </Button>
                  </Table.Cell>
                </Table.Row>
              ))}
            </Table>
          </Section>
        ))}
    </>
  );
};
