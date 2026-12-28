// TG's squash commit and its automatic changelog carry the same PR number.
// Local branches can have any number of commits, including local changelogs.
const single = 'Manual Mirror';
const batch = 'TG Mirror Batch';

function isMirrorLabel(label) {
  return label === single || label === batch;
}

// A maintainer can override the guess or opt back into edit checks.
export function manualMirror(events) {
  return events.findLast(
    (event) =>
      (event.event === 'labeled' || event.event === 'unlabeled') &&
      event.actor?.login !== 'github-actions[bot]' &&
      isMirrorLabel(event.label?.name),
  );
}

export async function detectMirror({ github, context }, pr = context.payload.pull_request) {
  if (!pr.number || pr.commits < 2) {
    return;
  }
  const commits = await github.paginate(github.rest.pulls.listCommits, {
    ...context.repo,
    pull_number: pr.number,
    per_page: 100,
  });
  const changes = new Set();
  const changelogs = new Set();
  for (const { author, commit } of commits) {
    const subject = commit.message.split('\n', 1)[0].trim();
    const change = subject.match(/\(#(\d+)\)$/);
    if (change) {
      changes.add(change[1]);
    } else if (author?.login === 'tgstation-ci[bot]') {
      const log = subject.match(/^Automatic changelog for PR #(\d+) \[ci skip\]$/);
      if (log) {
        changelogs.add(log[1]);
      }
    }
  }
  for (const number of changelogs) {
    if (changes.has(number)) {
      return commits.length === 2 ? single : batch;
    }
  }
}

// Read the current labels on reruns. On a new push the labeler may still be running.
export async function isMirrorPR({ github, context }) {
  const { data: pr } = await github.rest.pulls.get({
    ...context.repo,
    pull_number: context.payload.pull_request.number,
  });
  const labels = pr.labels.filter(({ name }) => isMirrorLabel(name));
  const detected = await detectMirror({ github, context }, pr);
  if (!labels.length && !detected) {
    return false;
  }
  const events = await github.paginate(github.rest.issues.listEventsForTimeline, {
    ...context.repo,
    issue_number: pr.number,
    per_page: 100,
  });
  // A force-push can replace a batch before the labeler removes its old label.
  for (const { name } of labels) {
    const added = events.findLast((event) => event.event === 'labeled' && event.label.name === name);
    if (added?.actor?.login !== 'github-actions[bot]') {
      return true;
    }
  }
  return Boolean(detected) && !manualMirror(events);
}
