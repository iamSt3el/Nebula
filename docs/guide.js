{
const side = document.querySelector('.side');
if (side && matchMedia('(max-width:860px)').matches) side.open = false;

document.querySelectorAll('pre.code').forEach(pre => {
  const b = document.createElement('button');
  b.type = 'button';
  b.className = 'copy';
  b.textContent = 'Copy';
  b.addEventListener('click', async () => {
    try { await navigator.clipboard.writeText(pre.querySelector('code').textContent); b.textContent = 'Copied'; }
    catch (e) { b.textContent = 'Select it'; }
    setTimeout(() => b.textContent = 'Copy', 1600);
  });
  pre.append(b);
});

const links = [...document.querySelectorAll('.toc a')];
if (links.length) {
  const heads = links.map(a => document.getElementById(a.hash.slice(1)));
  const mark = () => {
    let cur = 0;
    heads.forEach((h, i) => { if (h.getBoundingClientRect().top < 140) cur = i; });
    links.forEach((a, i) => a.classList.toggle('on', i === cur));
  };
  addEventListener('scroll', mark, { passive: true });
  mark();
}

const shots = [...document.querySelectorAll('a[data-full]')];
let view = null, at = 0;
function show(i) {
  at = (i + shots.length) % shots.length;
  const a = shots[at], img = a.querySelector('img');
  if (!view) {
    view = document.createElement('div');
    view.className = 'viewer';
    view.setAttribute('role', 'dialog');
    view.setAttribute('aria-modal', 'true');
    view.innerHTML = '<button type="button">Close</button><figure style="margin:0"><img alt=""><p></p></figure>';
    view.querySelector('button').addEventListener('click', close);
    view.addEventListener('click', e => { if (e.target === view) close(); });
    document.body.append(view);
    view.querySelector('button').focus();
  }
  view.querySelector('img').src = a.href;
  view.querySelector('img').alt = img.alt;
  view.querySelector('p').textContent = img.alt;
}
function close() { view?.remove(); view = null; shots[at]?.focus(); }
shots.forEach((a, i) => a.addEventListener('click', e => { e.preventDefault(); show(i); }));
addEventListener('keydown', e => {
  if (!view) return;
  if (e.key === 'Escape') close();
  if (e.key === 'ArrowRight') show(at + 1);
  if (e.key === 'ArrowLeft') show(at - 1);
});
}
