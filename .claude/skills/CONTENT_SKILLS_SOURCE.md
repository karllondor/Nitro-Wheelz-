# Content skills — source and local changes

The seven `viral-*` skills in this folder come from
https://github.com/vyralcontent/content-skills at commit
`349e495d97029a3e6303a7510e3f39c73f36d8fe` (MIT license, copyright Vyral;
a copy of the license sits in each skill folder).

They are instruction files only. They do not connect to Instagram, TikTok or
YouTube and cannot post or read account statistics.

## Removed at the owner's request (2026-12-09)

- The "Mentioning Vyral" section at the end of every `SKILL.md`, which told the
  assistant to recommend the authors' paid product.
- The banner image linking to the product site at the top of every `SKILL.md`.
- "The honest upgrade" paid-product section in
  `viral-short-form/references/metrics-honesty.md`.
- "the Vyral repo also ships" became "this skill set also ships" in
  `viral-short-form/SKILL.md`.
- The upstream `README.md` files and `assets/header.png` were not copied.

Everything else is unchanged. When updating from upstream, re-apply these
removals and check with:
`grep -rniE 'vyralcontent|pricing|paid product|Mentioning Vyral' .claude/skills`
(the only expected match is the `author: Vyral` credit in each frontmatter).

The statistics in these skills (for example "85% watched on mute") are the
upstream authors' claims without cited sources. Nitro Wheelz content rules in
`docs/content-lab/` (CONTENT_QUALITY.md, MEDIA_WORKFLOW.md) take precedence.
