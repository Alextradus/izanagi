---
name: jalon
description: Former name of /izanagi:milestone, kept for version 0.10 only. Tells the user the new name.
disable-model-invocation: true
argument-hint: "[framing|plan|slices|review|test|closing|convergent]"
---

# Jalon (renamed)

This command is now `/izanagi:milestone`. Its phases have English names: `framing`, `plan`, `slices`, `review`, `test`, `closing`, and `convergent` for the review alone.

Tell the user, in one line and in the language of the `language` key of `.izanagi/config.env` (`en` when the key or the file is missing), that `/izanagi:jalon` is renamed and that they should run `/izanagi:milestone` with the same argument, its phase name translated. Do nothing else: `/izanagi:milestone` can only be started by the user.

This alias is removed in the version after 0.10.
