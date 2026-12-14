# User-level skills: general, never company or project specific

The rules for these skills (general wording, `<company>-` prefix naming, where company skills live) are in the `rules-communication` skill; read it before adding to or editing any skill here.

- A skill that needs project context gets it from the project at run time (its CLAUDE.md, docs, code), not from the skill text. One that cannot be made neutral moves to a plugin or the project's own `.claude/skills/`.
- Before saving an edit, scan the text you added for names, paths and terms that only make sense in one project, and rewrite them.
- Feedback on a skill is captured as `skill:<name> | ...` with `bin/capture-lesson.sh` and applied by `/curate` as a general rule; a symlinked (vendored) skill is never edited that way.
