// EN / हिं toggle for the phone mockups, using the app's real shared strings.
import en from '../../../../shared/i18n/en.json';
import hi from '../../../../shared/i18n/hi.json';

const DICT = { en, hi };
const get = (obj, path) => path.split('.').reduce((a, k) => (a == null ? a : a[k]), obj);

export function setupI18nToggle(root = document) {
  const phones = root.querySelector('.phones');
  const btn = root.querySelector('.langtoggle');
  if (!phones || !btn) return;
  let lang = 'en';

  const apply = () => {
    phones.dataset.lang = lang;
    phones.querySelectorAll('[data-i18n]').forEach((node) => {
      const v = get(DICT[lang], node.dataset.i18n) ?? get(en, node.dataset.i18n);
      if (typeof v === 'string') node.textContent = v;
    });
    phones.querySelectorAll('.phone__screen').forEach((s) => s.setAttribute('lang', lang === 'hi' ? 'hi' : 'en'));
    const [e, h] = btn.querySelectorAll('span');
    e.classList.toggle('is-on', lang === 'en');
    h.classList.toggle('is-on', lang === 'hi');
    btn.setAttribute('aria-pressed', String(lang === 'hi'));
  };

  btn.addEventListener('click', () => {
    lang = lang === 'en' ? 'hi' : 'en';
    apply();
  });
  apply();
}
