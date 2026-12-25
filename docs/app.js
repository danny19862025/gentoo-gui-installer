const STORE_KEY = 'gentoo-gui-installer-steps';
const steps = [...document.querySelectorAll('.part > ol > li')];

function loadDone() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORE_KEY));
    return new Set(Array.isArray(saved) ? saved : []);
  } catch (error) {
    console.warn('Saved ticks could not be read:', error);
    return new Set();
  }
}

function saveDone() {
  try {
    localStorage.setItem(STORE_KEY, JSON.stringify([...done]));
  } catch (error) {
    console.warn('Ticks will not be kept after this visit:', error);
  }
}

const done = loadDone();

function render() {
  for (const step of steps) {
    const isDone = done.has(step.id);
    step.classList.toggle('done', isDone);
    step.querySelector('.done-box input').checked = isDone;
  }
  const count = steps.filter((step) => done.has(step.id)).length;
  document.getElementById('progressCount').textContent = String(count);
  document.getElementById('progressBar').value = count;
}

for (const step of steps) {
  const label = document.createElement('label');
  label.className = 'done-box';
  const box = document.createElement('input');
  box.type = 'checkbox';
  box.setAttribute('aria-label', `Step ${step.value} done`);
  box.addEventListener('change', () => {
    if (box.checked) done.add(step.id);
    else done.delete(step.id);
    saveDone();
    render();
  });
  label.append(box, 'Done');
  step.append(label);
}

document.getElementById('progress').hidden = false;
document.getElementById('progressReset').addEventListener('click', () => {
  done.clear();
  saveDone();
  render();
});
render();

for (const code of document.querySelectorAll('pre > code')) {
  const block = document.createElement('div');
  block.className = 'cmd';
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = 'Copy';
  button.setAttribute('aria-live', 'polite');
  button.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = 'Copied';
    } catch (error) {
      console.warn('Copy failed:', error);
      getSelection().selectAllChildren(code);
      button.textContent = 'Selected';
    }
    setTimeout(() => { button.textContent = 'Copy'; }, 1600);
  });
  const pre = code.parentElement;
  pre.tabIndex = 0;
  pre.replaceWith(block);
  block.append(pre, button);
}

const links = new Map([...document.querySelectorAll('.toc a')].map((a) => [a.hash.slice(1), a]));
const observer = new IntersectionObserver((entries) => {
  for (const entry of entries) {
    if (!entry.isIntersecting) continue;
    for (const link of links.values()) link.removeAttribute('aria-current');
    links.get(entry.target.id).setAttribute('aria-current', 'true');
  }
}, { rootMargin: '-25% 0px -70% 0px' });
document.querySelectorAll('.part').forEach((part) => observer.observe(part));
