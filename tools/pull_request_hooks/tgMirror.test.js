import assert from 'node:assert/strict';
import { get_updated_label_set } from './autoLabel.js';
import { detectMirror, isMirrorPR } from './tgMirror.js';

const change = (number) => ({ commit: { message: 'A TG change (#' + number + ')\n\nBody' } });
const log = (number, login = 'tgstation-ci[bot]') => ({
  author: { login },
  commit: { message: 'Automatic changelog for PR #' + number + ' [ci skip]' },
});
const single = 'Manual Mirror';
const batch = 'TG Mirror Batch';

function fixture(commits, labels = [], events = []) {
  const pr = { number: 7, labels: labels.map((name) => ({ name })), commits: commits.length };
  return {
    context: {
      repo: { owner: 'example', repo: 'game' },
      payload: { pull_request: pr },
    },
    github: {
      rest: {
        pulls: { listCommits: 'commits', get: async () => ({ data: pr }) },
        issues: { listEventsForTimeline: 'timeline' },
      },
      paginate: async (method, options) => {
        assert.equal(options.per_page, 100);
        if (method === 'timeline') {
          return events;
        }
        assert.equal(method, 'commits');
        assert.equal(options.pull_number, pr.number);
        return commits;
      },
    },
  };
}

const one = [change(98412), log(98412)];
const many = [change(98541), ...one, change(98515)];
for (const [commits, expected] of [
  [one, single],
  [many, batch],
  [[...one, change(98552), log(98552)], batch],
  [[...Array(100).fill(change(98541)), ...one], batch],
  [[change(1)], undefined],
  [[change(1), change(2), change(3)], undefined],
  [[change(1), log(2)], undefined],
  [[change(1), log(1, 'github-actions[bot]')], undefined],
  [[change(1), log(1, 'contributor')], undefined],
]) {
  const request = fixture(commits);
  assert.equal(await detectMirror(request), expected);
  assert.equal(await isMirrorPR(request), Boolean(expected));
  assert.deepEqual(await get_updated_label_set(request), expected ? [expected] : []);
}

for (const label of [single, batch]) {
  const request = fixture([change(1)], [label]);
  assert.equal(await isMirrorPR(request), true);
}
const manual = (event, name) => ({ event, label: { name }, actor: { login: 'maintainer' } });
assert.deepEqual(
  await get_updated_label_set(fixture(many, [], [manual('labeled', single)])),
  [single],
);
assert.deepEqual(
  await get_updated_label_set(fixture(one, [], [manual('unlabeled', single)])),
  [],
);

const grew = fixture(many, [single], [
  manual('labeled', 'Feature'),
  { ...manual('labeled', single), actor: { login: 'github-actions[bot]' } },
]);
assert.deepEqual(await get_updated_label_set(grew), [batch, 'Feature']);
const removed = fixture(one, [], [manual('unlabeled', single)]);
assert.equal(await isMirrorPR(removed), false);
const bot = { ...manual('unlabeled', single), actor: { login: 'github-actions[bot]' } };
assert.equal(await isMirrorPR(fixture(one, [], [bot])), true);
const previous = { ...bot, event: 'labeled' };
const replaced = fixture([change(1)], [single], [previous]);
assert.equal(await isMirrorPR(replaced), false);
assert.deepEqual(await get_updated_label_set(replaced), []);
assert.equal(await isMirrorPR(fixture(one, [single], [previous])), true);
const override = fixture([change(1)], [single], [previous, manual('labeled', single)]);
assert.equal(await isMirrorPR(override), true);

const rerun = fixture([change(1)]);
rerun.github.rest.pulls.get = async () => ({ data: { number: 7, commits: 1, labels: [{ name: batch }] } });
assert.equal(await isMirrorPR(rerun), true);
