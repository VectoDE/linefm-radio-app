// Image list for the web share images, derived from social_images.json.
// Pure functions without I/O so the list stays the same on every machine.
// The same rules are mirrored in test/tool/test_social_images.py.

/** File name of one share image, for example "og-privacy-en.png". */
export function imageFile(kind, key, lang) {
  return `${kind}-${key}-${lang}.png`;
}

/** Absolute URL of one share image on the Pages host. */
export function imageUrl(spec, kind, key, lang) {
  const base = spec.baseUrl.replace(/\/$/, '');
  const dir = spec.outDir.replace(/^web\/?/, '');
  return `${base}/${dir}/${imageFile(kind, key, lang)}`;
}

/** Text shown on one image: page label as kicker, the claim as subtitle. */
export function imageText(spec, page, lang) {
  const claim = spec.claim[lang];
  if (!page.label) {
    return { kicker: null, title: 'LINEFM', title2: 'RADIO', sub: claim, foot: spec.platforms };
  }
  return { kicker: 'LINEFM Radio', title: page.label[lang], title2: null, sub: claim, foot: null };
}

/** Every image to render: one Open Graph and one Twitter image per page and language. */
export function buildJobs(spec) {
  const jobs = [];
  for (const page of spec.pages) {
    for (const lang of Object.keys(page.html)) {
      for (const [kind, size] of Object.entries(spec.sizes)) {
        jobs.push({
          kind,
          key: page.key,
          lang,
          file: imageFile(kind, page.key, lang),
          width: size.width,
          height: size.height,
          theme: spec.theme,
          text: imageText(spec, page, lang),
        });
      }
    }
  }
  return jobs;
}
