const REPOSITORY = 'viralala/FootGuard';
const PAGE_SIZE = 30;

const formatDate = (value) => {
  const date = new Date(value);
  return Number.isNaN(date.getTime())
    ? 'Date unavailable'
    : new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' }).format(date);
};

function commitEntry(commit) {
  if (!commit?.sha || !commit.commit) return null;

  const item = document.createElement('li');
  item.className = 'commit-entry';

  const main = document.createElement('div');
  main.className = 'commit-entry__main';

  const message = document.createElement('h3');
  message.className = 'commit-entry__message';
  const link = document.createElement('a');
  link.href = `https://github.com/${REPOSITORY}/commit/${encodeURIComponent(commit.sha)}`;
  link.target = '_blank';
  link.rel = 'noopener noreferrer';
  link.textContent = commit.commit.message?.split(/\r?\n/, 1)[0] || 'Commit without a message';
  message.append(link);

  const meta = document.createElement('div');
  meta.className = 'commit-entry__meta mono';
  const author = document.createElement('span');
  author.textContent = commit.author?.login || commit.commit.author?.name || 'Unknown author';

  const time = document.createElement('time');
  const date = commit.commit.author?.date || commit.commit.committer?.date;
  if (date) time.dateTime = date;
  time.textContent = formatDate(date);

  const sha = document.createElement('a');
  sha.className = 'commit-entry__sha';
  sha.href = link.href;
  sha.target = '_blank';
  sha.rel = 'noopener noreferrer';
  sha.textContent = commit.sha.slice(0, 7);
  sha.setAttribute('aria-label', `View commit ${commit.sha}`);

  meta.append(author, time, sha);
  main.append(message, meta);
  item.append(main);
  return item;
}

export function initCommitHistory() {
  const list = document.querySelector('[data-commit-list]');
  const status = document.querySelector('[data-commit-status]');
  const more = document.querySelector('[data-commit-more]');
  const count = document.querySelector('[data-commit-count]');
  if (!list || !status || !more) return;

  let page = 1;
  let loaded = 0;
  let hasMore = true;
  let loading = false;

  const loadNextPage = async () => {
    if (loading || !hasMore) return;
    loading = true;
    more.disabled = true;
    status.textContent = loaded ? 'Loading older commits…' : 'Loading public commit history…';

    try {
      const url = new URL(`https://api.github.com/repos/${REPOSITORY}/commits`);
      url.searchParams.set('per_page', String(PAGE_SIZE));
      url.searchParams.set('page', String(page));
      const response = await fetch(url, {
        headers: { Accept: 'application/vnd.github+json' },
      });
      if (!response.ok) throw new Error(`GitHub returned HTTP ${response.status}`);

      const commits = await response.json();
      if (!Array.isArray(commits)) throw new Error('GitHub returned an unexpected commit list');

      if (commits.length === 0) {
        hasMore = false;
        status.textContent = loaded
          ? `All ${loaded} commits in the repository are shown.`
          : 'No commits were found in this repository.';
        more.hidden = true;
        return;
      }

      commits.forEach((commit) => {
        const entry = commitEntry(commit);
        if (entry) list.append(entry);
      });
      loaded += commits.length;
      page += 1;
      hasMore = commits.length === PAGE_SIZE;
      if (count) count.textContent = `${loaded} ${loaded === 1 ? 'commit' : 'commits'} loaded`;
      status.textContent = hasMore
        ? `Showing ${loaded} commits. Load older commits to continue through the full history.`
        : `All ${loaded} commits in the repository are shown.`;
      more.hidden = !hasMore;
    } catch (error) {
      console.error('[commits] Unable to load GitHub commit history', error);
      if (count && !loaded) count.textContent = 'History unavailable';
      status.textContent = loaded
        ? `Could not load older commits. ${loaded} commits are shown so far; try again or open the repository on GitHub.`
        : 'Could not load the commit history. Please open the repository on GitHub.';
      more.hidden = !hasMore;
    } finally {
      loading = false;
      more.disabled = false;
    }
  };

  more.addEventListener('click', loadNextPage);
  loadNextPage();
}
